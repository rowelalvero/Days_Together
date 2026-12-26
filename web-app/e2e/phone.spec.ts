import { spawn } from 'node:child_process';
import { expect, test } from '@playwright/test';
import { hasBackend, pair, signUp } from './backend';
import { heading, signIn } from './pages';
import { watch } from './watch';

test.skip(!hasBackend || !process.env.E2E_FLUTTER, 'runs the phone app’s own code: set E2E_FLUTTER=1 with Flutter installed');
if (process.env.CI && !process.env.E2E_FLUTTER) throw new Error('Set E2E_FLUTTER=1');

test('the phone’s own code and the open website: photos, chat, notes, presence and a deletion both agree to', async ({ page, browserName }) => {
  test.skip(browserName !== 'chromium', 'once is enough: it tests the phone, not the browser');
  test.setTimeout(6 * 60_000);
  const [ana, ben] = await Promise.all([signUp('Ana'), signUp('Ben')]);
  const coupleId = await pair(ana, ben, 'Our Quiet Year');

  // On GitHub, Flutter would otherwise hold back what the phone says until it is done.
  const phone = spawn('flutter', ['test', '--no-pub', '--reporter', 'expanded', 'web-app/e2e/phone/website_test.dart'], {
    cwd: '..',
    shell: process.platform === 'win32',
    env: { ...process.env, PHONE_COUPLE: coupleId, PHONE_PARTNER: ana.id, PHONE_EMAIL: ben.email, PHONE_PASSWORD: ben.password },
  });
  let said = '';
  for (const stream of [phone.stdout, phone.stderr]) stream.on('data', (text) => (said += text));
  const done = new Promise<number | null>((resolve) => phone.on('close', resolve));
  // A phone that fails says why; waiting on for the page would hide it.
  const failed = done.then((code) => {
    if (code !== 0) throw new Error(`The phone's side failed:\n${said.slice(-3000)}`);
  });

  const website = async () => {
    const problems = await watch(page);
    await expect.poll(() => /PHONE (\{.*\})/.exec(said)?.[1], { timeout: 4 * 60_000 }).toBeTruthy();
    const { code } = JSON.parse(/PHONE (\{.*\})/.exec(said)![1]!);
    await signIn(page, ana);
    await heading(page, 'Our Quiet Year');

    await page.getByRole('link', { name: 'Chat' }).click();
    await expect(page.getByText('Phone here ❤️')).toBeVisible({ timeout: 20_000 });
    await expect(page.getByText('Online')).toBeVisible();
    await page.getByLabel('Message', { exact: true }).fill('Web here ❤️');
    await page.keyboard.press('Enter');

    await page.getByRole('link', { name: 'Photos' }).click();
    await page.getByLabel('Recovery code').fill(code);
    await page.getByRole('button', { name: 'Unlock photos' }).click();
    const picture = page.getByAltText('From the phone', { exact: true });
    expect(await picture.evaluate((i: HTMLImageElement) => i.decode().then(() => i.naturalWidth))).toBe(1);
    await picture.click();
    await heading(page, 'From the phone');
    await expect(page.getByText('Taken on the pier')).toBeVisible();
    await page.getByLabel('Add a note').fill('Lovely light');
    await page.getByRole('button', { name: 'Add note' }).click();
    await expect(page.getByLabel('Add a note')).toHaveValue('');
    const theirs = page.url();

    await page.goto('/memories/new');
    await page.getByLabel('Title').fill('From the web');
    await page.getByLabel('Add photos').setInputFiles({ name: 'page.png', mimeType: 'image/png', buffer: await page.screenshot() });
    await expect(page.getByAltText('Photo 1')).toBeVisible();
    await page.getByRole('button', { name: 'Save memory' }).click();
    await heading(page, 'From the web');

    await page.goto(theirs);
    await page.getByRole('button', { name: 'Ask to delete' }).click();
    await page.getByRole('button', { name: 'Send request' }).click();
    // The phone agrees by itself, and the open page notices.
    await expect(page.getByText('This memory is no longer here')).toBeVisible({ timeout: 30_000 });
    expect(problems()).toEqual([]);
    // Closed, so the phone sees her leave.
    await page.close();
  };
  try {
    await Promise.all([website(), failed]);
  } finally {
    phone.kill();
  }
});

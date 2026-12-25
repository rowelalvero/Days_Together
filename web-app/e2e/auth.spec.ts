import { AxeBuilder } from '@axe-core/playwright';
import { expect, test, type BrowserContext, type Page } from '@playwright/test';
import { hasBackend, pair, resetLink, signUp, type Person } from './backend';
import { watch } from './watch';

test.skip(!hasBackend, 'needs a local Supabase: set E2E_SUPABASE_URL and E2E_SUPABASE_ANON_KEY');

let ana: Person;
let cara: Person;
test.beforeAll(async () => {
  const [a, ben, c] = await Promise.all(['Ana', 'Ben', 'Cara'].map(signUp));
  await pair(a!, ben!, 'Our Quiet Year');
  ana = a!;
  cara = c!;
});

async function signIn(page: Page, { email, password }: Pick<Person, 'email' | 'password'>) {
  await page.goto('/sign-in');
  await page.getByLabel('Email').fill(email);
  await page.getByLabel('Password').fill(password);
  await page.getByRole('button', { name: 'Sign in' }).click();
}
const heading = (page: Page, name: string) => expect(page.getByRole('heading', { level: 1, name })).toBeVisible();
const sessionCookies = async (context: BrowserContext) =>
  (await context.cookies()).filter((c) => /^sb-.*-auth-token(\.\d+)?$/.test(c.name)).sort((a, b) => a.name.localeCompare(b.name));

test('signed out, every page leads to sign-in', async ({ page }) => {
  for (const path of ['/', '/home', '/memories', '/settings', '/setup', '/reset-password']) {
    await page.goto(path);
    expect(new URL(page.url()).pathname, path).toBe('/sign-in');
  }
});

test('a partner signs in, sees their space, and signs out of this browser only', async ({ page, context }) => {
  const problems = await watch(page);
  const accessible = async () => expect((await new AxeBuilder({ page }).analyze()).violations.map((v) => v.id)).toEqual([]);
  await page.goto('/sign-in');
  await accessible();

  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await expect(page.getByText('Ana and Ben')).toBeVisible();
  await accessible();
  await page.getByRole('link', { name: 'Photos' }).click();
  await heading(page, 'Photos');
  await expect(page.getByRole('link', { name: 'Photos' })).toHaveAttribute('aria-current', 'page');
  await page.goto('/sign-in');
  await heading(page, 'Our Quiet Year');

  const otherTab = await context.newPage();
  await otherTab.goto('/home');
  await heading(otherTab, 'Our Quiet Year');

  await page.getByRole('link', { name: 'Settings' }).click();
  await heading(page, 'Settings');
  await accessible();
  await page.getByRole('button', { name: 'Sign out' }).click();
  await heading(page, 'Sign in');
  await heading(otherTab, 'Sign in');
  expect(await sessionCookies(context)).toEqual([]);
  await page.goBack();
  await heading(page, 'Sign in');
  expect(problems()).toEqual([]);

  expect((await ana.phone.auth.refreshSession()).error).toBeNull();
});

test('a wrong password is explained and opens nothing', async ({ page, context }) => {
  await signIn(page, { email: ana.email, password: 'not-the-password' });
  await expect(page.getByRole('alert').filter({ hasText: "don't match" })).toBeVisible();
  expect(await sessionCookies(context)).toEqual([]);
});

test('someone in no couple never reaches a shared space', async ({ page }) => {
  await signIn(page, cara);
  await heading(page, 'Finish on your phone');
  for (const path of ['/home', '/photos', '/settings']) {
    await page.goto(path);
    await heading(page, 'Finish on your phone');
    expect(await page.content()).not.toContain('Our Quiet Year');
  }
  await page.getByRole('button', { name: 'Check again' }).click();
  await heading(page, 'Finish on your phone');
});

test('an expired session is renewed, a forged one is refused', async ({ page, context }) => {
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');

  // An open page would renew the session itself.
  await page.goto('about:blank');

  // Rewrites the stored session without changing its length, so its split over cookies stays.
  const rewrite = async (change: (session: string) => string) => {
    const parts = await sessionCookies(context);
    const prefix = 'base64-';
    const stored = parts.map((c) => c.value).join('');
    expect(stored.startsWith(prefix)).toBe(true);
    const changed = change(Buffer.from(stored.slice(prefix.length), 'base64url').toString());
    let rest = prefix + Buffer.from(changed).toString('base64url');
    expect(rest).toHaveLength(stored.length);
    await context.addCookies(parts.map((c) => {
      const value = rest.slice(0, c.value.length);
      rest = rest.slice(c.value.length);
      return { ...c, value };
    }));
    return changed;
  };

  const expired = await rewrite((s) => s.replace(/"expires_at":\d{10}/, '"expires_at":1000000000'));
  expect(expired).toContain('"expires_at":1000000000');
  // Without scripts, so only the server can have renewed it.
  const html = await (await context.request.get('/home')).text();
  expect(html.includes('Our Quiet Year')).toBe(true);
  const renewed = (await sessionCookies(context)).map((c) => c.value).join('');
  expect(Buffer.from(renewed.slice(7), 'base64url').toString()).not.toContain('"expires_at":1000000000');

  // Same shape and a date in the future, but a signature the server never made.
  await rewrite((s) => s.replace(/("access_token":"[^".]+\.[^".]+\.)([^"]+)"/, (_, head: string, sig: string) => `${head}${'A'.repeat(sig.length)}"`));
  await page.goto('/home');
  await heading(page, 'Sign in');
});

test('a reset link leads to a new password and ends the other sessions', async ({ page }) => {
  const problems = await watch(page);
  const dana = await signUp('Dana');
  await page.goto('/sign-in');
  await page.getByRole('link', { name: 'Forgot your password?' }).click();
  await page.getByLabel('Email').fill(dana.email);
  await page.getByRole('button', { name: 'Send reset link' }).click();
  await expect(page.getByRole('status')).toContainText('a reset link is on its way');

  let link: string | undefined;
  await expect.poll(async () => (link = await resetLink(dana.email))).toBeTruthy();
  await page.goto(link!);
  await heading(page, 'Choose a new password');
  expect(page.url()).not.toContain('code=');
  expect((await new AxeBuilder({ page }).analyze()).violations.map((v) => v.id)).toEqual([]);
  await page.goto('/home');
  await heading(page, 'Choose a new password');

  await page.getByLabel('New password', { exact: true }).fill('a-better-password-2');
  await page.getByLabel('Confirm new password').fill('a-better-password-2');
  await page.getByRole('button', { name: 'Save password' }).click();
  await heading(page, 'Finish on your phone');
  expect((await dana.phone.auth.refreshSession()).error).not.toBeNull();

  await page.getByRole('button', { name: 'Sign out' }).click();
  await heading(page, 'Sign in');
  await page.goto(link!);
  await expect(page.getByText('That link is no longer valid')).toBeVisible();
  expect(problems()).toEqual([]);

  await signIn(page, dana);
  await expect(page.getByRole('alert').filter({ hasText: "don't match" })).toBeVisible();
  await signIn(page, { email: dana.email, password: 'a-better-password-2' });
  await heading(page, 'Finish on your phone');
});

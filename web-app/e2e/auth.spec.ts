import { AxeBuilder } from '@axe-core/playwright';
import { expect, test, type BrowserContext, type Page } from '@playwright/test';
import { hasBackend, pair, resetLink, sessionIsAlive, signUp, visitor, type Person } from './backend';
import { watch } from './watch';

test.skip(!hasBackend, 'needs a local Supabase: set E2E_SUPABASE_URL and E2E_SUPABASE_ANON_KEY');

let ana: Person;
let ben: Person;
let cara: Person;
test.beforeAll(async () => {
  const [a, b, c] = await Promise.all(['Ana', 'Ben', 'Cara'].map(signUp));
  await pair(a!, b!, 'Our Quiet Year');
  ana = a!;
  ben = b!;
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
/** What the browser keeps, joined from however many cookies it takes. */
const storedSession = async (context: BrowserContext) => {
  const stored = (await sessionCookies(context)).map((c) => c.value).join('');
  expect(stored).toMatch(/^base64-/);
  return Buffer.from(stored.slice('base64-'.length), 'base64url').toString();
};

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
  const { refresh_token } = JSON.parse(await storedSession(context));
  // Slow enough that leaving the page early would cancel it.
  await page.route('**/auth/v1/logout*', async (route) => {
    await new Promise((r) => setTimeout(r, 300));
    await route.continue();
  });
  await page.getByRole('button', { name: 'Sign out' }).click();
  await heading(page, 'Sign in');
  await heading(otherTab, 'Sign in');
  expect(await sessionIsAlive(refresh_token)).toBe(false);
  expect(await sessionCookies(context)).toEqual([]);
  await page.goBack();
  await heading(page, 'Sign in');
  expect(problems()).toEqual([]);

  expect((await ana.phone.auth.refreshSession()).error).toBeNull();
});

test('the other partner opens the same space', async ({ page, context }) => {
  await signIn(page, ben);
  await heading(page, 'Our Quiet Year');
  await expect(page.getByText('Ben and Ana')).toBeVisible();
  // Kept when the browser closes, as the phone keeps it.
  for (const { expires } of await sessionCookies(context)) expect(expires).toBeGreaterThan(Date.now() / 1000 + 86_400);
  expect((await page.goto('/no-such-page'))?.status()).toBe(404);
});

test('a wrong password and an unknown account get the same answer, and open nothing', async ({ page, context }) => {
  for (const email of [ana.email, 'nobody@e2e.local']) {
    await signIn(page, { email, password: 'not-the-password' });
    await expect(page.getByRole('alert').filter({ hasText: "That email and password don't match." })).toBeVisible();
    expect(await sessionCookies(context)).toEqual([]);
  }
  await page.goto('/forgot-password');
  await page.getByLabel('Email').fill('nobody@e2e.local');
  await page.getByRole('button', { name: 'Send reset link' }).click();
  await expect(page.getByRole('status')).toContainText('If that email has an account');
});

test('past the pages, the server lets partners in and keeps everyone else out', async () => {
  const space = (await ben.phone.from('couples').select('id, story_title')).data;
  expect(space).toMatchObject([{ story_title: 'Our Quiet Year' }]);
  const { id } = space![0]!;

  for (const outsider of [cara.phone, visitor()]) {
    expect((await outsider.from('couples').select('id').eq('id', id)).data ?? []).toEqual([]);
    expect((await outsider.from('users').select('id').eq('id', ana.id)).data ?? []).toEqual([]);
    expect((await outsider.from('couples').update({ story_title: 'Taken' }).eq('id', id).select('id')).data ?? []).toEqual([]);
    expect((await outsider.from('users').update({ display_name: 'Taken' }).eq('id', ana.id).select('id')).data ?? []).toEqual([]);
  }
  expect((await ana.phone.from('couples').select('story_title')).data).toEqual([{ story_title: 'Our Quiet Year' }]);
  expect((await ana.phone.from('users').select('display_name').eq('id', ana.id)).data).toEqual([{ display_name: 'Ana' }]);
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
    const changed = change(await storedSession(context));
    let rest = `base64-${Buffer.from(changed).toString('base64url')}`;
    expect(rest).toHaveLength(parts.map((c) => c.value).join('').length);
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
  expect(await storedSession(context)).not.toContain('"expires_at":1000000000');

  // Same shape and a date in the future, but a signature the server never made.
  await rewrite((s) => s.replace(/("access_token":"[^".]+\.[^".]+\.)([^"]+)"/, (_, head: string, sig: string) => `${head}${'A'.repeat(sig.length)}"`));
  await page.goto('/home');
  await heading(page, 'Sign in');
});

/** Asks for a reset link on this page and returns the one that was emailed. */
async function askForLink(page: Page, email: string): Promise<string> {
  await page.goto('/sign-in');
  await page.getByRole('link', { name: 'Forgot your password?' }).click();
  // The sign-in page has an Email field too.
  await heading(page, 'Reset your password');
  await page.getByLabel('Email').fill(email);
  // The page keeps the server's reason to itself, so the test asks for it.
  const answered = page.waitForResponse((r) => r.url().includes('/auth/v1/recover') && r.request().method() === 'POST');
  await page.getByRole('button', { name: 'Send reset link' }).click();
  const answer = await answered;
  expect(answer.ok(), `${answer.status()} ${await answer.text()}`).toBe(true);
  await expect(page.getByRole('status')).toContainText('a reset link is on its way');
  let link: string | undefined;
  await expect.poll(async () => (link = await resetLink(email))).toBeTruthy();
  return link!;
}

test('a reset link opened in another browser signs nobody in', async ({ page, browser, baseURL }) => {
  const link = await askForLink(page, cara.email);
  const elsewhere = await browser.newContext({ baseURL });
  const other = await elsewhere.newPage();
  await other.goto(link);
  await expect(other.getByText('was opened in a different browser')).toBeVisible();
  expect(await sessionCookies(elsewhere)).toEqual([]);
  await elsewhere.close();
});

test('a reset link leads to a new password and ends the other sessions', async ({ page }) => {
  const problems = await watch(page);
  const dana = await signUp('Dana');
  const link = await askForLink(page, dana.email);
  await page.goto(link);
  await heading(page, 'Choose a new password');
  expect(page.url()).not.toContain('code=');
  expect((await new AxeBuilder({ page }).analyze()).violations.map((v) => v.id)).toEqual([]);
  await page.goto('/home');
  await heading(page, 'Choose a new password');

  await page.getByLabel('New password', { exact: true }).fill(dana.password);
  await page.getByLabel('Confirm new password').fill(dana.password);
  await page.getByRole('button', { name: 'Save password' }).click();
  await expect(page.getByRole('alert').filter({ hasText: 'your current password' })).toBeVisible();
  // The browser logs the refusal itself; nothing else may go wrong.
  expect(problems().filter((p) => !p.includes('422'))).toEqual([]);
  const refused = problems().length;

  await page.getByLabel('New password', { exact: true }).fill('a-better-password-2');
  await page.getByLabel('Confirm new password').fill('a-better-password-2');
  await page.getByRole('button', { name: 'Save password' }).click();
  await heading(page, 'Finish on your phone');
  expect((await dana.phone.auth.refreshSession()).error).not.toBeNull();

  await page.getByRole('button', { name: 'Sign out' }).click();
  await heading(page, 'Sign in');
  await page.goto(link);
  await expect(page.getByText('That link is no longer valid')).toBeVisible();
  expect(problems().slice(refused)).toEqual([]);

  await signIn(page, dana);
  await expect(page.getByRole('alert').filter({ hasText: "don't match" })).toBeVisible();
  await signIn(page, { email: dana.email, password: 'a-better-password-2' });
  await heading(page, 'Finish on your phone');
});

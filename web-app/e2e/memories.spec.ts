import { expect, test } from '@playwright/test';
import { hasBackend, must, pair, signUp, type Person } from './backend';
import { accessible, heading, signIn } from './pages';
import { watch } from './watch';

test.skip(!hasBackend, 'needs a local Supabase: set E2E_SUPABASE_URL and E2E_SUPABASE_ANON_KEY');

let ana: Person;
let ben: Person;
let coupleId: string;
test.beforeAll(async () => {
  const [a, b] = await Promise.all(['Ana', 'Ben'].map(signUp));
  coupleId = await pair(a!, b!, 'Our Quiet Year');
  ana = a!;
  ben = b!;
});

/** As the phone writes one. */
async function fromPhone(author: Person, title: string, extra: Record<string, unknown> = {}): Promise<string> {
  const row = { couple_id: coupleId, title, description: '', date: '2026-03-01T08:30:00Z', mood: '🥳', ...extra };
  return must(await author.phone.from('timeline_items').insert(row).select('id').single()).data!.id;
}
const onPhone = async (reader: Person, id: string) => must(await reader.phone.from('timeline_items').select().eq('id', id).maybeSingle()).data;

test('a memory added on the web reaches the partner, takes edits and notes, and goes when deleted', async ({ page }) => {
  const problems = await watch(page);
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Memories' }).click();
  await heading(page, 'Memories');
  await page.getByRole('link', { name: 'Add memory' }).click();
  await heading(page, 'New memory');
  await accessible(page);
  await page.getByRole('button', { name: 'Save memory' }).click();
  await expect(page.getByText('Give this memory a title')).toBeVisible();
  const told = page.waitForRequest('**/api/partner-notice');
  await page.getByLabel('Title').fill('First swim of the year');
  await page.getByLabel('What happened').fill('Cold.\nWorth it.');
  await page.getByLabel('When').fill('2026-01-02T07:15');
  await page.getByLabel('Where').fill('Baler');
  await page.getByText('Laughing').click();
  await page.getByRole('button', { name: 'Save memory' }).click();
  await heading(page, 'First swim of the year');
  const id = new URL(page.url()).pathname.split('/').pop()!;
  expect((await told).postDataJSON()).toEqual({ notice: 'memoryAdded', itemId: id });
  await expect(page.getByText('Added by you')).toBeVisible();
  await accessible(page);

  const local = await page.evaluate(() => new Date('2026-01-02T07:15').toISOString());
  const saved = await onPhone(ben, id);
  expect(saved).toMatchObject({ title: 'First swim of the year', description: 'Cold.\nWorth it.', location: 'Baler', mood: '😂', created_by: ana.id, photo_urls: [] });
  expect(new Date(saved.date).toISOString()).toBe(local);

  await page.getByLabel('Add a note').fill('Your lips were blue');
  await page.getByRole('button', { name: 'Add note' }).click();
  await expect(page.getByRole('listitem').filter({ hasText: 'Your lips were blue' })).toContainText('You');
  await expect(page.getByLabel('Add a note')).toHaveValue('');
  expect((await onPhone(ben, id)).comments).toMatchObject([{ content: 'Your lips were blue', authorId: ana.id, authorName: 'Ana' }]);

  await page.getByRole('button', { name: 'Pin', exact: true }).click();
  await expect(page.getByRole('button', { name: 'Unpin', exact: true })).toBeVisible();

  await page.getByRole('link', { name: 'Edit' }).click();
  await heading(page, 'Edit memory');
  await expect(page.getByLabel('When')).toHaveValue('2026-01-02T07:15');
  await page.getByLabel('Title').fill('First swim');
  await page.getByRole('button', { name: 'Save changes' }).click();
  await heading(page, 'First swim');
  expect(await onPhone(ben, id)).toMatchObject({ title: 'First swim', is_pinned: true, comments: [{ content: 'Your lips were blue' }] });

  await page.getByRole('link', { name: 'Memories' }).click();
  await expect(page.getByRole('region', { name: 'January 2026' }).getByRole('link', { name: 'First swim' })).toBeVisible();
  await accessible(page);
  await page.getByRole('link', { name: 'First swim' }).click();
  await page.getByRole('button', { name: 'Delete', exact: true }).click();
  await accessible(page);
  await page.getByRole('button', { name: 'Delete memory' }).click();
  await heading(page, 'Memories');
  await expect(page.getByRole('link', { name: 'First swim' })).toHaveCount(0);
  expect(await onPhone(ben, id)).toBeNull();
  expect(problems()).toEqual([]);
});

test("a partner's memory: notes and pins are shared, its words are not", async ({ page }) => {
  const id = await fromPhone(ben, 'The night market');
  must(await ben.phone.rpc('add_timeline_comment', { p_item_id: id, p_comment: { id: crypto.randomUUID(), authorName: 'Ben', content: 'Best corn', date: '2026-03-01T20:00:00.000', isPinned: false } }));
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.goto(`/memories/${id}`);
  await heading(page, 'The night market');
  await expect(page.getByText('Added by Ben')).toBeVisible();
  await expect(page.getByRole('link', { name: 'Edit' })).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'Delete note' })).toHaveCount(0);
  await page.getByRole('button', { name: 'Pin note' }).click();
  await expect(page.getByRole('button', { name: 'Unpin note' })).toBeVisible();

  await page.getByRole('button', { name: 'Ask to delete' }).click();
  await page.getByRole('button', { name: 'Send request' }).click();
  await expect(page.getByText('Request sent to Ben')).toBeVisible();
  expect(must(await ben.phone.from('deletion_requests').select('target_id, requested_by, status')).data).toEqual([{ target_id: id, requested_by: ana.id, status: 'pending' }]);
  expect(await onPhone(ben, id)).toMatchObject({ title: 'The night market' });

  await page.goto(`/memories/${id}/edit`);
  await expect(page.getByText('Only the person who added this memory')).toBeVisible();
});

test('an edit made elsewhere meanwhile is shown, not overwritten', async ({ page }) => {
  const id = await fromPhone(ana, 'Rain on the roof', { image_path: '/phone/only.jpg' });
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.goto(`/memories/${id}/edit`);
  await page.getByLabel('Title').fill('Rain, all night');
  must(await ana.phone.from('timeline_items').update({ title: 'Rain and thunder' }).eq('id', id));
  await page.getByRole('button', { name: 'Save changes' }).click();
  await expect(page.getByRole('region', { name: 'The version saved elsewhere' })).toContainText('Rain and thunder');
  expect(await onPhone(ana, id)).toMatchObject({ title: 'Rain and thunder' });
  await page.getByRole('button', { name: 'Save over it' }).click();
  await heading(page, 'Rain, all night');
  expect(await onPhone(ana, id)).toMatchObject({ title: 'Rain, all night', image_path: '/phone/only.jpg' });
});

test('every memory is listed once, across pages and equal dates', async ({ page }) => {
  const title = (n: number) => `Page ${String(n).padStart(2, '0')}`;
  const rows = Array.from({ length: 65 }, (_, n) => ({ couple_id: coupleId, title: title(n), date: `2020-05-0${1 + (n % 3)}T10:00:00.${n % 2 ? '123456' : '123999'}Z` }));
  must(await ben.phone.from('timeline_items').insert(rows));
  await signIn(page, ben);
  await heading(page, 'Our Quiet Year');
  await page.goto('/memories');
  const older = page.getByRole('button', { name: 'Show older memories' });
  const entries = page.getByRole('main').getByRole('listitem');
  for (let seen = 30; ; seen += 30) {
    await expect.poll(() => entries.count()).toBeGreaterThanOrEqual(Math.min(seen, 65));
    if ((await entries.count()) < seen) break;
    await older.click();
  }
  const titles = (await page.getByRole('link', { name: /^Page \d\d$/ }).allTextContents()).sort();
  expect(titles).toEqual(rows.map((r) => r.title));
});

test('an outsider with the address sees nothing', async ({ page }) => {
  const [cara, dan] = await Promise.all(['Cara', 'Dan'].map(signUp));
  await pair(cara!, dan!, 'Another Story');
  const id = await fromPhone(ana, 'Only ours');
  await signIn(page, cara!);
  await heading(page, 'Another Story');
  await page.goto(`/memories/${id}`);
  await expect(page.getByRole('heading', { name: 'This memory is no longer here' })).toBeVisible();
  await page.goto(`/memories/${id}/edit`);
  await expect(page.getByText('This memory is no longer here')).toBeVisible();
  await page.goto('/memories');
  await expect(page.getByRole('heading', { name: 'Your story begins here' })).toBeVisible();
  await expect(page.getByText('Only ours')).toHaveCount(0);
  expect((await page.goto('/memories/not-an-id'))!.status()).toBe(404);
});

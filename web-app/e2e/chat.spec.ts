import { expect, test } from '@playwright/test';
import { hasBackend, must, pair, signUp, type Person } from './backend';
import { accessible, heading, signIn } from './pages';
import { watch } from './watch';

test.skip(!hasBackend, 'needs a local Supabase: set E2E_SUPABASE_URL and E2E_SUPABASE_ANON_KEY');

let ana: Person;
let ben: Person;
let coupleId: string;
test.beforeEach(async () => {
  const [a, b] = await Promise.all(['Ana', 'Ben'].map(signUp));
  coupleId = await pair(a!, b!, 'Our Quiet Year');
  ana = a!;
  ben = b!;
});

const onPhone = async () => must(await ben.phone.from('love_notes').select().eq('type', 'chat').order('created_at')).data!;
const say = (who: Person, content: string, extra = {}) => ({ couple_id: coupleId, type: 'chat', sender_id: who.id, content, ...extra });

test('messages go both ways, and yours can be deleted', async ({ page }) => {
  const problems = await watch(page);
  must(await ben.phone.from('love_notes').insert([say(ben, 'Are you up?'), say(ben, 'scrapbook:9f0c'), { ...say(ben, 'not for the chat'), type: 'text' }]));
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Chat' }).click();
  await heading(page, 'Ben');
  const log = page.getByRole('log');
  await expect(log.getByText('Are you up?')).toBeVisible();
  await expect(log.getByText('A scrapbook note.')).toBeVisible();
  await expect(log.getByText('not for the chat')).toHaveCount(0);
  await expect(page.getByRole('button', { name: 'Delete message' })).toHaveCount(0);

  await page.getByLabel('Message', { exact: true }).fill('Now I am\n<b>awake</b>');
  await page.getByRole('button', { name: 'Send message' }).click();
  await expect(log.getByText('<b>awake</b>')).toBeVisible();
  await expect.poll(async () => (await onPhone()).at(-1)).toMatchObject({ content: 'Now I am\n<b>awake</b>', sender_id: ana.id });
  await accessible(page);

  // From the phone while the page is open.
  must(await ben.phone.from('love_notes').insert(say(ben, 'Good morning')));
  await expect(log.getByText('Good morning')).toBeVisible({ timeout: 15_000 });

  await page.getByRole('button', { name: 'Delete message' }).click();
  await page.getByRole('dialog').getByRole('button', { name: 'Delete message' }).click();
  // Behind an open dialog nothing has a role, so the log would seem empty before the delete.
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(log.getByText('<b>awake</b>')).toHaveCount(0);
  expect((await onPhone()).map((m) => m.content)).not.toContain('Now I am\n<b>awake</b>');
  expect(problems()).toEqual([]);
});

test('a message written offline waits, also across pages, and goes once', async ({ page, context }) => {
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Memories' }).click();
  await heading(page, 'Memories');
  await page.getByRole('link', { name: 'Chat' }).click();
  await heading(page, 'Ben');
  await expect(page.getByText('No messages yet.')).toBeVisible();
  await context.setOffline(true);
  await page.getByLabel('Message', { exact: true }).fill('Are you there?');
  await page.keyboard.press('Enter');
  await expect(page.getByText('Not sent.')).toBeVisible();
  await context.setOffline(false);
  await page.getByRole('link', { name: 'Memories' }).click();
  await heading(page, 'Memories');
  await page.getByRole('link', { name: 'Chat' }).click();
  await page.getByRole('button', { name: 'Send again' }).click();
  await expect(page.getByText('Not sent.')).toHaveCount(0);
  await expect.poll(async () => (await onPhone()).map((m) => m.content)).toEqual(['Are you there?']);
});

test('a long conversation opens at its end and loads back to its start', async ({ page }) => {
  // The quota is 30 messages a minute each.
  for (const who of [ana, ben]) must(await who.phone.from('love_notes').insert(Array.from({ length: 28 }, (_, i) => say(who, `${who === ana ? 'a' : 'b'}${i}`))));
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.goto('/chat');
  const bubbles = page.getByRole('log').locator('p.rounded-md');
  await expect(bubbles).toHaveCount(50);
  await expect(bubbles.last()).toBeInViewport();
  await page.getByRole('button', { name: 'Show older messages' }).click();
  await expect(bubbles).toHaveCount(56);
  await expect(page.getByRole('button', { name: 'Show older messages' })).toHaveCount(0);
  expect(new Set(await bubbles.allTextContents()).size).toBe(56);
});

test('the server refuses a message in another’s name, a change to one, and outsiders', async () => {
  expect((await ana.phone.from('love_notes').insert(say(ben, 'I agree'))).error?.code).toBe('42501');
  const { id } = must(await ben.phone.from('love_notes').insert(say(ben, 'Mine')).select('id').single()).data!;
  expect(must(await ana.phone.from('love_notes').delete().eq('id', id).select('id')).data).toEqual([]);
  expect(must(await ana.phone.from('love_notes').update({ content: 'x' }).eq('id', id).select('id')).data).toEqual([]);
  const cara = await signUp('Cara');
  expect(must(await cara.phone.from('love_notes').select('id')).data).toEqual([]);
  expect((await cara.phone.from('love_notes').insert(say(cara, 'hi'))).error?.code).toBe('42501');
});

test('the start date is set together and everything counts from it', async ({ page }) => {
  const problems = await watch(page);
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Set the day your story began' }).click();
  await heading(page, 'Anniversary');
  await page.getByRole('button', { name: 'Set the date' }).click();
  await page.getByLabel('Date', { exact: true }).fill('2024-05-12');
  await page.getByLabel('Time (optional)').fill('18:30');
  await page.getByRole('button', { name: 'Save date' }).click();
  await expect(page.getByText('Since May 12, 2024 at 6:30 PM')).toBeVisible();
  await expect(page.getByRole('region', { name: 'Behind you' }).getByText('2nd anniversary')).toBeVisible();
  await accessible(page);
  expect(must(await ben.phone.from('couples').select('start_date, start_time_hour, start_time_minute').single()).data).toEqual({
    start_date: '2024-05-12T00:00:00+00:00',
    start_time_hour: 18,
    start_time_minute: 30,
  });
  const cara = await signUp('Cara');
  expect(must(await cara.phone.from('couples').update({ start_date: '2020-01-01' }).eq('id', coupleId).select('id')).data).toEqual([]);
  expect(problems()).toEqual([]);
});

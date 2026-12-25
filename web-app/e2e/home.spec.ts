import { expect, test } from '@playwright/test';
import { hasBackend, makePhotoKey, must, pair, signUp, type Person } from './backend';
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

test('home gathers the day: the count, the question, what is coming and what was', async ({ page }) => {
  const problems = await watch(page);
  const in5 = new Date(Date.now() + 5 * 86_400_000);
  const digits = `${in5.getFullYear()}-${String(in5.getMonth() + 1).padStart(2, '0')}-${String(in5.getDate()).padStart(2, '0')}`;
  must(await ben.phone.from('couples').update({ start_date: '2024-05-12T00:00:00' }).eq('id', coupleId));
  must(await ben.phone.from('calendar_events').insert({ couple_id: coupleId, title: 'Boat trip', date: `${digits}T00:00:00`, type: 3 }));
  must(await ben.phone.from('bucket_list').insert({ couple_id: coupleId, title: 'Already done', order_index: 0, is_completed: true, scheduled_at: `${digits}T00:00:00` }));
  must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'Lanterns', date: '2026-03-01T08:30:00Z' }));

  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await expect(page.getByText('days together')).toBeVisible();
  await expect(page.getByRole('region', { name: 'Coming up' }).getByRole('listitem')).toHaveText(/Boat trip.*in 5 days/);
  await expect(page.getByRole('region', { name: 'Recent memories' }).getByRole('link', { name: 'Lanterns' })).toBeVisible();

  const today = await page.evaluate(() => new Date().toLocaleDateString('sv'));
  must(await ben.phone.rpc('answer_daily_question', { p_date: today, p_question: 'What song?', p_answer: 'The one in the taxi' }));
  await page.reload();
  const question = page.getByRole('region', { name: 'Today’s question' });
  await expect(question.getByText('What song?')).toBeVisible();
  await expect(question.getByText('The one in the taxi')).toHaveCount(0);
  await accessible(page);
  await question.getByLabel('Your answer').fill('Ours, obviously');
  await question.getByRole('button', { name: 'Share answer' }).click();
  await expect(question.getByText('The one in the taxi')).toBeVisible();
  await accessible(page);
  expect(must(await ben.phone.from('daily_questions').select('question, answers').single()).data).toEqual({
    question: 'What song?',
    answers: { [ben.id]: 'The one in the taxi', [ana.id]: 'Ours, obviously' },
  });
  expect(problems()).toEqual([]);
});

test('long names and titles wrap, and what has focus is never behind the bottom bar', async ({ page }) => {
  const long = 'Donaudampfschifffahrtsgesellschaftskapitänsmützenabzeichen';
  must(await ana.phone.from('couples').update({ story_title: long }).eq('id', coupleId));
  must(await ben.phone.from('timeline_items').insert([1, 2, 3].map((n) => ({ couple_id: coupleId, title: `${long} ${n}`, date: '2026-03-01T08:30:00Z' }))));
  await page.setViewportSize({ width: 320, height: 480 });
  await signIn(page, ana);
  await expect(page.getByRole('region', { name: 'Recent memories' }).getByRole('listitem')).toHaveCount(3);
  expect(await page.evaluate(() => document.documentElement.scrollWidth - innerWidth)).toBeLessThanOrEqual(0);

  const bar = (await page.getByRole('navigation').boundingBox())!.y;
  let inMain = 0;
  for (let i = 0; i < 12; i++) {
    await page.keyboard.press('Tab');
    const focused = page.locator('main :focus');
    if (!(await focused.count())) continue;
    inMain++;
    const box = (await focused.boundingBox())!;
    expect(box.y + box.height, await focused.evaluate((e) => e.outerHTML.slice(0, 80))).toBeLessThanOrEqual(bar);
  }
  expect(inMain).toBeGreaterThan(3);
});

test('requests: one is approved and its item goes, one is kept, one is withdrawn', async ({ page }) => {
  const problems = await watch(page);
  const event = async (who: Person, title: string) =>
    must(await who.phone.from('calendar_events').insert({ couple_id: coupleId, title, date: '2026-05-01T00:00:00' }).select('id').single()).data!.id;
  const [old, dear, bens] = [await event(ana, 'Old plan'), await event(ana, 'Dear plan'), await event(ben, 'His plan')];
  for (const id of [old, dear]) must(await ben.phone.rpc('request_deletion', { p_table: 'calendar_events', p_id: id }));
  must(await ana.phone.rpc('request_deletion', { p_table: 'calendar_events', p_id: bens }));

  await signIn(page, ana);
  await expect(page.getByText('Ben asked to delete 2 things you added.')).toBeVisible();
  await page.getByRole('link', { name: 'Review' }).click();
  await heading(page, 'Deletion requests');
  await accessible(page);
  await page.getByRole('button', { name: 'Delete Old plan' }).click();
  await page.getByRole('button', { name: 'Delete it' }).click();
  await expect(page.getByText('Old plan')).toHaveCount(0);
  await page.getByRole('button', { name: 'Keep Dear plan' }).click();
  await page.getByRole('button', { name: 'Withdraw His plan' }).click();
  await expect(page.getByText('Nothing is waiting.')).toBeVisible();
  expect(must(await ben.phone.from('calendar_events').select('title').order('title')).data).toEqual([{ title: 'Dear plan' }, { title: 'His plan' }]);
  expect(must(await ben.phone.from('deletion_requests').select('target_id, status')).data).toEqual([{ target_id: dear, status: 'declined' }]);
  expect(problems()).toEqual([]);
});

test('name, photo and notification settings reach the server and the partner', async ({ page }) => {
  const problems = await watch(page);
  const phone = await makePhotoKey(ben, coupleId);
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.goto('/settings');
  await expect(page.getByLabel('Change photo')).toHaveCount(0);
  await page.getByRole('link', { name: 'Unlock your photos' }).click();
  await page.getByLabel('Recovery code').fill(phone.code);
  await page.getByRole('button', { name: 'Unlock photos' }).click();
  await expect(page.getByText('No photos yet')).toBeVisible();

  await page.goto('/settings');
  // The page is alive once it knows the photo key.
  await expect(page.getByLabel('Change photo')).toBeEnabled();
  await expect(page.getByLabel('Your name')).toHaveValue('Ana');
  await page.getByLabel('Your name').fill('Anya');
  await page.getByRole('button', { name: 'Save name' }).click();
  await expect(page.getByText('Name saved')).toBeVisible();
  await page.getByLabel('Change photo').setInputFiles({ name: 'me.png', mimeType: 'image/png', buffer: await page.screenshot() });
  await expect(page.getByText('Photo saved')).toBeVisible();
  await expect(page.getByRole('main').locator('img')).toBeVisible();
  await accessible(page);
  const profile = must(await ben.phone.from('users').select('display_name, avatar_url').eq('id', ana.id).single()).data!;
  expect(profile.display_name).toBe('Anya');
  expect([...(await phone.open(profile.avatar_url, 'avatars')).subarray(0, 3)]).toEqual([0xff, 0xd8, 0xff]);

  await page.getByRole('link', { name: 'Notifications' }).click();
  await heading(page, 'Notifications');
  await page.getByRole('switch', { name: 'Calendar' }).click();
  await expect(page.getByRole('switch', { name: 'Calendar' })).not.toBeChecked();
  await page.getByRole('switch', { name: 'Quiet hours' }).click();
  await page.getByLabel('From').fill('21:30');
  await page.getByLabel('Until').focus();
  await accessible(page);
  await expect
    .poll(async () => must(await ana.phone.from('user_notification_preferences').select('calendar_enabled, chat_enabled, quiet_hours_enabled, quiet_hours_start').single()).data)
    .toEqual({ calendar_enabled: false, chat_enabled: true, quiet_hours_enabled: true, quiet_hours_start: '21:30' });
  // One person's settings are nobody else's to read.
  expect(must(await ben.phone.from('user_notification_preferences').select('user_id')).data).toEqual([{ user_id: ben.id }]);
  expect(problems()).toEqual([]);
});

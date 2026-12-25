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
  must(await a!.phone.from('couples').update({ start_date: '2024-05-12T00:00:00.000' }).eq('id', coupleId));
  ana = a!;
  ben = b!;
});

const listOnPhone = async () => must(await ben.phone.from('bucket_list').select().order('order_index')).data!;

test('the bucket list: add, tick off, reorder, edit and delete', async ({ page }) => {
  const problems = await watch(page);
  must(await ben.phone.from('bucket_list').insert({ couple_id: coupleId, title: 'Ride a night train', order_index: 0 }));
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Activities' }).click();
  await heading(page, 'Activities');

  await page.getByRole('button', { name: 'Add adventure' }).click();
  await accessible(page);
  await page.getByLabel('What do you want to do?').fill('Grow a lemon tree');
  await page.getByLabel('Date (optional)').fill('2099-03-04');
  await page.getByLabel('Time (optional)').fill('17:30');
  await page.getByRole('button', { name: 'Add to list' }).click();
  await expect(page.getByText('March 4, 2099 at 5:30 PM')).toBeVisible();
  expect((await listOnPhone())[1]).toMatchObject({ title: 'Grow a lemon tree', order_index: 1, scheduled_at: '2099-03-04T17:30:00+00:00', created_by: ana.id });

  await page.getByRole('checkbox', { name: 'Ride a night train' }).click();
  await expect(page.getByText('1 of 2 done')).toBeVisible();
  expect((await listOnPhone())[0]).toMatchObject({ is_completed: true, completed_at: expect.any(String) });

  await page.getByRole('button', { name: 'Reorder' }).click();
  await page.getByRole('button', { name: 'Move Grow a lemon tree up' }).click();
  await expect(page.getByRole('main').getByRole('listitem').first()).toContainText('Grow a lemon tree');
  await expect.poll(async () => (await listOnPhone()).map((i) => i.title)).toEqual(['Grow a lemon tree', 'Ride a night train']);
  await page.getByRole('button', { name: 'Done reordering' }).click();
  await accessible(page);

  await page.getByRole('button', { name: 'Edit Grow a lemon tree' }).click();
  await page.getByLabel('What do you want to do?').fill('Grow two lemon trees');
  await page.getByLabel('Date (optional)').fill('');
  await page.getByRole('button', { name: 'Save changes' }).click();
  await expect(page.getByRole('checkbox', { name: 'Grow two lemon trees' })).toBeVisible();
  expect((await listOnPhone())[0]).toMatchObject({ title: 'Grow two lemon trees', scheduled_at: null });

  await page.getByRole('button', { name: 'Ask to delete Ride a night train' }).click();
  await page.getByRole('button', { name: 'Send request' }).click();
  await expect(page.getByText('Request sent to Ben')).toBeVisible();
  await page.getByRole('button', { name: 'Delete Grow two lemon trees' }).click();
  await page.getByRole('button', { name: 'Delete adventure' }).click();
  // While it is open, the page behind it is hidden from role queries.
  await expect(page.getByRole('dialog')).toHaveCount(0);
  await expect(page.getByRole('checkbox', { name: 'Grow two lemon trees' })).toHaveCount(0);
  expect(await listOnPhone()).toMatchObject([{ title: 'Ride a night train', order_index: 0 }]);
  expect(problems()).toEqual([]);
});

// West of UTC, a date read as an instant would land on the day before.
test.describe('in Los Angeles', () => {
  test.use({ timezoneId: 'America/Los_Angeles' });

  test('the calendar keeps each day where the phone put it', async ({ page }) => {
    const problems = await watch(page);
    await page.clock.setFixedTime(new Date('2026-05-12T19:00:00Z'));
    const event = (title: string, date: string, extra = {}) => ({ couple_id: coupleId, title, date: `${date}T00:00:00.000`, type: 4, ...extra });
    must(await ben.phone.from('calendar_events').insert([event('Boat trip', '2026-05-12', { hour: 8, minute: 15, type: 3 }), event('Name day', '2020-05-20', { is_recurring_yearly: true }), event('Not this year', '2025-05-12')]));
    // 9 pm on the 12th here; already the 13th in UTC.
    must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'Fireflies', date: '2026-05-13T04:00:00Z' }));
    // No session refresh against a frozen clock: sign in is all it needs.
    await signIn(page, ana);
    await heading(page, 'Our Quiet Year');
    await page.goto('/activities/calendar');
    const day = page.getByRole('region', { name: 'May 12, 2026' });
    await expect(day.getByRole('listitem')).toHaveText([/2 years together/, /Boat trip.*8:15 AM · Travel/, /Fireflies/]);
    await expect(day.getByRole('button', { name: /Edit/ })).toHaveCount(0);
    await expect(day.getByRole('button', { name: 'Ask to delete Boat trip' })).toBeVisible();
    await accessible(page);

    await page.getByRole('button', { name: 'May 20, 2026, 1 item' }).click();
    await expect(page.getByRole('region', { name: 'May 20, 2026' }).getByText('Name day')).toBeVisible();

    await page.getByRole('button', { name: 'Next month' }).click();
    await expect(page.getByRole('heading', { name: 'June 2026' })).toBeVisible();
    await page.getByRole('button', { name: 'June 7, 2026' }).click();
    await page.getByRole('button', { name: 'Add event' }).click();
    await accessible(page);
    await page.getByLabel('Title').fill('Dinner at eight');
    await page.getByLabel('Time (optional)').fill('20:00');
    await page.getByRole('dialog').getByRole('button', { name: 'Add event' }).click();
    await expect(page.getByRole('region', { name: 'June 7, 2026' }).getByText('8:00 PM · Date')).toBeVisible();
    const saved = must(await ben.phone.from('calendar_events').select().eq('title', 'Dinner at eight').single()).data!;
    expect(saved).toMatchObject({ date: '2026-06-07T00:00:00+00:00', hour: 20, minute: 0, type: 2, is_recurring_yearly: false, created_by: ana.id });

    await page.getByRole('button', { name: 'Delete Dinner at eight' }).click();
    await page.getByRole('button', { name: 'Delete event' }).click();
    await expect(page.getByText('Nothing on this day yet.')).toBeVisible();
    expect(must(await ben.phone.from('calendar_events').select('id').eq('id', saved.id)).data).toEqual([]);
    expect(problems()).toEqual([]);
  });
});

test('past the page, the server refuses a partner’s words and an outsider’s everything', async () => {
  const mine = { couple_id: coupleId, title: 'Mine', date: '2026-05-01T00:00:00.000' };
  const { id } = must(await ana.phone.from('calendar_events').insert(mine).select('id').single()).data!;
  expect((await ben.phone.from('calendar_events').update({ title: 'Yours' }).eq('id', id)).error?.code).toBe('42501');
  expect(must(await ben.phone.from('calendar_events').delete().eq('id', id).select('id')).data).toEqual([]);
  const cara = await signUp('Cara');
  expect(must(await cara.phone.from('calendar_events').select('id')).data).toEqual([]);
  expect((await cara.phone.from('bucket_list').insert({ couple_id: coupleId, title: 'x' })).error?.code).toBe('42501');
});

import { expect, test, type Route } from '@playwright/test';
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

const memory = async (author: Person, title: string) =>
  must(await author.phone.from('timeline_items').insert({ couple_id: coupleId, title, description: title, location: title, date: new Date().toISOString() }).select('id').single()).data!.id as string;

for (const [width, theme] of [[320, 'dark'], [768, 'light'], [1440, 'dark']] as const) {
  test(`every page fits and is accessible at ${width} pixels, ${theme}, with long words in it`, async ({ page, context, baseURL }) => {
    test.slow();
    const long = 'Donaudampfschifffahrtsgesellschaftskapitänsmützenabzeichen';
    const today = new Date().toLocaleDateString('sv');
    must(await ana.phone.from('couples').update({ story_title: long, start_date: '2016-06-17T00:00:00' }).eq('id', coupleId));
    const [mine, theirs] = [await memory(ana, long), await memory(ben, long)];
    for (const { phone, id } of [ana, ben]) {
      must(await phone.from('calendar_events').insert({ couple_id: coupleId, title: long, description: long, date: `${today}T00:00:00`, type: 2 }));
      must(await phone.from('bucket_list').insert({ couple_id: coupleId, title: long, order_index: 0 }));
      must(await phone.from('love_notes').insert({ couple_id: coupleId, type: 'chat', sender_id: id, content: long + long }));
    }
    must(await ben.phone.rpc('request_deletion', { p_table: 'timeline_items', p_id: mine }));

    const problems = await watch(page);
    await context.addCookies([{ name: 'theme', value: theme, url: baseURL! }]);
    await page.setViewportSize({ width, height: 800 });
    await signIn(page, ana);
    await heading(page, long);
    // What each page shows once its content is there.
    const pages: Record<string, string> = {
      '/home': 'Ben asked to delete something you added.',
      '/memories': long,
      '/memories/new': 'New memory',
      [`/memories/${mine}`]: 'Added by you',
      [`/memories/${mine}/edit`]: 'Edit memory',
      [`/memories/${theirs}`]: 'Added by Ben',
      '/activities': long,
      '/activities/calendar': long,
      '/photos': 'Recovery code',
      '/chat': long + long,
      '/anniversary': 'days together',
      '/settings': 'Your name',
      '/settings/notifications': 'Quiet hours',
      '/settings/deletion-requests': 'Ben asked to delete your memory.',
    };
    for (const [path, content] of Object.entries(pages)) {
      await test.step(path, async () => {
        await page.goto(path);
        await expect(page.getByRole('main').getByText(content).first()).toBeVisible();
        expect(await page.evaluate(() => document.documentElement.scrollWidth - innerWidth), 'sideways scroll').toBeLessThanOrEqual(0);
        await accessible(page);
      });
    }
    expect(problems()).toEqual([]);
  });
}

test('a memory goes only when its author agrees, on both screens', async ({ page, browser }) => {
  const id = await memory(ana, 'The blue door');
  const other = await browser.newPage();
  await Promise.all([signIn(page, ana), signIn(other, ben)]);
  await Promise.all([page, other].map((p) => heading(p, 'Our Quiet Year')));

  await other.goto(`/memories/${id}`);
  await heading(other, 'The blue door');
  await other.getByRole('button', { name: 'Ask to delete' }).click();
  await other.getByRole('button', { name: 'Send request' }).click();
  await expect(other.getByText('Request sent to Ana')).toBeVisible();

  // Ben can't answer for her, nor go around her.
  const request = must(await ben.phone.from('deletion_requests').select('id').single()).data!;
  expect((await ben.phone.rpc('resolve_deletion_request', { p_request_id: request.id, p_approve: true })).data?.success).not.toBe(true);
  expect((await ben.phone.from('timeline_items').delete().eq('id', id).select('id')).data ?? []).toEqual([]);
  await heading(other, 'The blue door');

  await page.getByRole('link', { name: 'Review' }).click();
  await heading(page, 'Deletion requests');
  await page.getByRole('button', { name: 'Delete The blue door' }).click();
  await page.getByRole('button', { name: 'Delete it' }).click();
  await expect(page.getByText('Nothing is waiting.')).toBeVisible();
  await expect(other.getByText('This memory is no longer here')).toBeVisible({ timeout: 15_000 });
  expect(must(await ana.phone.from('timeline_items').select('id')).data).toEqual([]);
  await other.close();
});

test('when the server fails, a list says so and comes back, and nothing written is lost', async ({ page }) => {
  await memory(ben, 'Still here');
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  const answer = (status: number, code: string) => (route: Route) =>
    route.fulfill({ status, headers: { 'access-control-allow-origin': '*' }, json: { code, message: 'secret detail' } });

  await page.route('**/rest/v1/timeline_items*', answer(500, 'XX000'));
  await page.goto('/memories');
  await expect(page.getByRole('main').getByRole('alert')).toContainText('Something went wrong. Please try again.', { timeout: 15_000 });
  await expect(page.getByText('secret detail')).toHaveCount(0);
  await accessible(page);
  await page.unroute('**/rest/v1/timeline_items*');
  await page.getByRole('button', { name: 'Try again' }).click();
  await expect(page.getByRole('link', { name: 'Still here' })).toBeVisible();

  await page.goto('/memories/new');
  await page.getByLabel('Title').fill('Typed once');
  const save = page.getByRole('button', { name: 'Save memory' });
  await page.route('**/rest/v1/timeline_items*', answer(400, 'RL429'));
  await save.click();
  await expect(page.getByText("That's a lot in a short time.")).toBeVisible();
  await page.unroute('**/rest/v1/timeline_items*');
  // Saved, but the answer is lost on the way back.
  await page.route('**/rest/v1/timeline_items*', async (route) => {
    if (route.request().method() !== 'POST') return route.continue();
    await route.fetch();
    await route.abort();
  });
  await save.click();
  await expect(page.getByText("Can't reach the server.")).toBeVisible();
  await expect(page.getByLabel('Title')).toHaveValue('Typed once');
  await page.unroute('**/rest/v1/timeline_items*');
  await save.click();
  await heading(page, 'Typed once');
  expect(must(await ben.phone.from('timeline_items').select('title').eq('title', 'Typed once')).data).toHaveLength(1);
});

import { expect, test, type Page, type WebSocketRoute } from '@playwright/test';
import { hasBackend, must, pair, signUp, type Person } from './backend';
import { heading, signIn } from './pages';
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
test.afterEach(() => Promise.all([ana, ben].map((p) => p.phone.removeAllChannels())));

const say = async (content: string) =>
  must(await ben.phone.from('love_notes').insert({ couple_id: coupleId, type: 'chat', sender_id: ben.id, content }).select('id').single()).data!.id as string;
const openChat = async (page: Page) => {
  await page.getByRole('link', { name: 'Chat' }).click();
  await heading(page, 'Ben');
};
/** Seen by a page that is live: the wait is shorter than the 10 seconds between questions without. */
const soon = { timeout: 5_000 };
/** Two quick ones in a row: the first alone could come from a reload or the 10-second question. */
async function live(page: Page) {
  await expect(async () => {
    for (const text of [`ping ${Math.random()}`, `pong ${Math.random()}`]) {
      await say(text);
      await expect(page.getByText(text)).toBeVisible({ timeout: 2_000 });
    }
  }).toPass({ timeout: 30_000 });
}
/** The phone's own way in, with another's name if told to. */
function join(person: Person, as = person.id) {
  const seen = new Set<string>();
  const channel = person.phone.channel(`couple_presence_${coupleId}`, { config: { private: true } });
  channel.on('presence', { event: 'sync' }, () => {
    seen.clear();
    for (const p of Object.values(channel.presenceState<{ user_id: string }>()).flat()) seen.add(p.user_id);
  });
  const status = new Promise<string>((resolve) =>
    channel.subscribe(async (s) => {
      if (s === 'SUBSCRIBED') await channel.track({ user_id: as, online_at: new Date().toISOString() });
      resolve(s);
    }),
  );
  return { seen, status, leave: () => person.phone.removeChannel(channel) };
}

test("the partner's changes appear on an open page, and go when deleted", async ({ page }) => {
  const problems = await watch(page);
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await openChat(page);
  await live(page);
  const message = await say('Look outside');
  await expect(page.getByText('Look outside')).toBeVisible(soon);
  must(await ben.phone.from('love_notes').delete().eq('id', message));
  await expect(page.getByText('Look outside')).toHaveCount(0, soon);

  await page.getByRole('link', { name: 'Home' }).click();
  await heading(page, 'Our Quiet Year');
  const memories = page.getByRole('region', { name: 'Recent memories' });
  await expect(memories.getByText('None yet.')).toBeVisible();
  const memory = must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'Snow', date: new Date().toISOString() }).select('id').single()).data!;
  await expect(memories.getByRole('link', { name: 'Snow' })).toBeVisible(soon);
  must(await ben.phone.from('timeline_items').update({ title: 'First snow' }).eq('id', memory.id));
  await expect(memories.getByRole('link', { name: 'First snow' })).toBeVisible(soon);

  const day = await page.evaluate(() => new Date().toLocaleDateString('sv'));
  const coming = page.getByRole('region', { name: 'Coming up' });
  must(await ben.phone.from('calendar_events').insert({ couple_id: coupleId, title: 'Sledding', date: `${day}T00:00:00`, type: 2 }));
  await expect(coming.getByText('Sledding')).toBeVisible(soon);
  must(await ben.phone.from('bucket_list').insert({ couple_id: coupleId, title: 'Build an igloo', order_index: 0, scheduled_at: `${day}T00:00:00` }));
  await expect(coming.getByText('Build an igloo')).toBeVisible(soon);
  must(await ben.phone.rpc('answer_daily_question', { p_date: day, p_question: 'Warm enough?', p_answer: 'Hardly' }));
  await expect(page.getByText('Ben has answered.')).toBeVisible(soon);

  const mine = must(await ana.phone.from('calendar_events').insert({ couple_id: coupleId, title: 'Hot bath', date: `${day}T00:00:00`, type: 2 }).select('id').single()).data!;
  must(await ben.phone.rpc('request_deletion', { p_table: 'calendar_events', p_id: mine.id }));
  await expect(page.getByText('Ben asked to delete something you added.')).toBeVisible(soon);
  const request = must(await ben.phone.from('deletion_requests').select('id').single()).data!;
  must(await ben.phone.from('deletion_requests').delete().eq('id', request.id));
  await expect(page.getByText('Ben asked to delete something you added.')).toHaveCount(0, soon);

  must(await ben.phone.from('users').update({ display_name: 'Benji' }).eq('id', ben.id));
  await expect(page.getByText('Ana and Benji')).toBeVisible(soon);
  must(await ben.phone.from('couples').update({ story_title: 'Our Loud Year' }).eq('id', coupleId));
  await heading(page, 'Our Loud Year');
  // The page has been refreshed; a dialog's styles must still pass its policy.
  await page.getByRole('link', { name: 'Activities' }).click();
  await page.getByRole('button', { name: 'Add adventure' }).click();
  await expect(page.getByRole('dialog')).toBeVisible();
  expect(problems()).toEqual([]);
});

test('both partners on the web: messages cross at once, and each sees the other online', async ({ page, browser }) => {
  const other = await browser.newPage();
  await Promise.all([signIn(page, ana), signIn(other, ben)]);
  await Promise.all([page, other].map((p) => heading(p, 'Our Quiet Year')));
  await Promise.all([page, other].map((p) => p.getByRole('link', { name: 'Chat' }).click()));
  await heading(page, 'Ben');
  await heading(other, 'Ana');
  await Promise.all([page, other].map((p) => expect(p.getByText('Online')).toBeVisible(soon)));
  await live(page);
  await live(other);
  await other.getByLabel('Message', { exact: true }).fill('Made it home');
  await other.keyboard.press('Enter');
  await expect(page.getByText('Made it home')).toBeVisible(soon);
  await page.getByLabel('Message', { exact: true }).fill('Finally');
  await page.keyboard.press('Enter');
  await expect(other.getByText('Finally')).toBeVisible(soon);
  // Sent once, shown once, on both sides.
  await Promise.all([page, other].map((p) => expect(p.getByText('Finally')).toHaveCount(1)));
  await other.close();
  await expect(page.getByText('Online')).toHaveCount(0, soon);
});

test("phone and web see each other online; an outsider can't look or pretend", async ({ page }) => {
  const cara = await signUp('Cara');
  // An outsider, on the couple's channel and under the partner's name.
  const stranger = join(cara, ben.id);
  expect(await stranger.status).toBe('CHANNEL_ERROR');
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  const phone = join(ben);
  expect(await phone.status).toBe('SUBSCRIBED');
  await expect(page.getByText('Online')).toBeVisible(soon);
  await expect.poll(() => [...phone.seen].sort(), soon).toEqual([ana.id, ben.id].sort());
  await phone.leave();
  await expect(page.getByText('Online')).toHaveCount(0, soon);
  expect([...stranger.seen]).toEqual([]);
  await cara.phone.removeAllChannels();
});

test('what changed while the connection was lost is there when it returns; without one, chat still asks', async ({ page }) => {
  test.slow();
  let blocked = false;
  let open: WebSocketRoute[] = [];
  await page.routeWebSocket(/\/realtime\//, (ws) => {
    if (blocked) return void ws.close();
    ws.connectToServer();
    open.push(ws);
  });
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await openChat(page);
  await live(page);
  blocked = true;
  await Promise.all(open.map((ws) => ws.close()));
  open = [];
  await say('Can you hear me?');
  // Nobody tells the page; it asks.
  await expect(page.getByText('Can you hear me?')).toBeVisible({ timeout: 15_000 });

  await page.getByRole('link', { name: 'Memories' }).click();
  await heading(page, 'Memories');
  await expect(page.getByText('Your story begins here')).toBeVisible();
  must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'While you were away', date: new Date().toISOString() }));
  // The list doesn't ask, so only the returning connection can bring it.
  await page.waitForTimeout(1_500);
  await expect(page.getByText('While you were away')).toHaveCount(0);
  blocked = false;
  await expect(page.getByText('While you were away')).toBeVisible({ timeout: 25_000 });
});

test('a feed the server closes is joined again', async ({ page }) => {
  let server!: WebSocketRoute;
  await page.routeWebSocket(/\/realtime\//, (ws) => {
    server = ws;
    ws.connectToServer();
  });
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await openChat(page);
  await live(page);
  const phone = join(ben);
  await expect(page.getByText('Online')).toBeVisible(soon);
  // As when the token runs out.
  for (const topic of [`web:${coupleId}`, `couple_presence_${coupleId}`]) server.send(JSON.stringify([null, null, `realtime:${topic}`, 'phx_close', {}]));
  await expect(page.getByText('Online')).toHaveCount(0, soon);
  await expect(page.getByText('Online')).toBeVisible({ timeout: 10_000 });
  await live(page);
  await phone.leave();
});

test('a partner who unlinks is gone from the open page; unlinking yourself closes the space', async ({ page }) => {
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await openChat(page);
  await live(page);
  must(await ben.phone.rpc('disconnect_relationship_workspace'));
  await heading(page, 'Chat');
  must(await ana.phone.rpc('disconnect_relationship_workspace'));
  await expect(page).toHaveURL(/\/setup$/, { timeout: 10_000 });
});

test('while the site can’t be reached, a change or a link never loses the page and what is being typed', async ({ page }) => {
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await openChat(page);
  await live(page);
  const draft = page.getByLabel('Message', { exact: true });
  await draft.fill('Half a thought');
  const site = (url: URL) => url.port === '3100';
  await page.route(site, (route) => route.abort());
  must(await ben.phone.from('users').update({ display_name: 'Benji' }).eq('id', ben.id));
  await page.waitForTimeout(2_000);
  await expect(draft).toHaveValue('Half a thought');
  await page.unroute(site);
  await heading(page, 'Benji');
  await expect(draft).toHaveValue('Half a thought');

  // A link waits as well, and is followed once the site is back.
  await page.route(site, (route) => route.abort());
  await page.getByRole('link', { name: 'Settings' }).click();
  await page.waitForTimeout(1_500);
  await page.unroute(site);
  await heading(page, 'Settings');
});

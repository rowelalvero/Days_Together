import { expect, test, type Page } from '@playwright/test';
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

const unlock = async (page: Page, code: string) => {
  await page.getByLabel('Recovery code').fill(code);
  await page.getByRole('button', { name: 'Unlock photos' }).click();
};
const width = (page: Page, name: string) => page.getByAltText(name, { exact: true }).evaluate((i: HTMLImageElement) => i.decode().then(() => i.naturalWidth));

test("the recovery code opens the phone's photos, and the phone opens the web's", async ({ page }) => {
  const problems = await watch(page);
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  const picture = await page.screenshot({ clip: { x: 0, y: 0, width: 640, height: 480 } });
  const phone = await makePhotoKey(ben, coupleId);
  const path = `couples/${coupleId}/timeline/m_1_0.jpg`;
  await phone.upload(path, new Uint8Array(picture));
  must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'Lanterns', date: '2026-03-01T08:30:00Z', network_image_url: path, photo_urls: [path] }));
  must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'Only words', date: '2026-03-02T08:30:00Z' }));

  await page.getByRole('link', { name: 'Photos' }).click();
  await heading(page, 'Photos');
  await accessible(page);
  await unlock(page, `${phone.code.slice(0, -1)}${phone.code.endsWith('A') ? 'B' : 'A'}`);
  await expect(page.getByText('That code doesn’t open your photos.')).toBeVisible();
  await unlock(page, phone.code.toLowerCase());
  expect(await width(page, 'Lanterns')).toBe(640);
  await expect(page.getByRole('main').getByRole('listitem')).toHaveCount(1);
  await accessible(page);

  // Kept on this device, in a form no script can read.
  await page.reload();
  expect(await width(page, 'Lanterns')).toBe(640);
  await page.getByAltText('Lanterns').click();
  await heading(page, 'Lanterns');
  expect(await width(page, 'Photo of Lanterns')).toBe(640);
  await accessible(page);

  await page.goto('/memories/new');
  await page.getByLabel('Title').fill('Two pictures');
  await page.getByLabel('Add photos').setInputFiles([
    { name: 'one.png', mimeType: 'image/png', buffer: picture },
    { name: 'notes.png', mimeType: 'image/png', buffer: Buffer.from('not a picture') },
  ]);
  await expect(page.getByText('This browser can’t read one of those files.')).toBeVisible();
  await page.getByLabel('Add photos').setInputFiles({ name: 'large.png', mimeType: 'image/png', buffer: await large(page) });
  await expect(page.getByAltText('Photo 2')).toBeVisible();
  await accessible(page);
  await page.getByRole('button', { name: 'Save memory' }).click();
  await heading(page, 'Two pictures');
  expect(await width(page, 'Photo 2 of 2 of Two pictures')).toBe(2048);
  const saved = must(await ben.phone.from('timeline_items').select().eq('title', 'Two pictures').single()).data!;
  expect(saved).toMatchObject({ is_image_card: true, network_image_url: saved.photo_urls[0] });
  for (const ref of saved.photo_urls) expect([...(await phone.open(ref)).subarray(0, 3)]).toEqual([0xff, 0xd8, 0xff]);

  // Taking the first away makes the second the cover.
  await page.getByRole('link', { name: 'Edit' }).click();
  await page.getByRole('button', { name: 'Remove photo 1' }).click();
  await page.getByRole('button', { name: 'Save changes' }).click();
  await heading(page, 'Two pictures');
  await expect(page.getByAltText('Photo of Two pictures')).toBeVisible();
  expect(must(await ben.phone.from('timeline_items').select('network_image_url, photo_urls').eq('id', saved.id).single()).data).toEqual({
    network_image_url: saved.photo_urls[1],
    photo_urls: [saved.photo_urls[1]],
  });

  // Signing out takes the key along.
  await page.goto('/settings');
  await page.getByRole('button', { name: 'Sign out' }).click();
  await page.waitForURL('**/sign-in');
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Photos' }).click();
  await expect(page.getByLabel('Recovery code')).toBeVisible();
  expect(problems()).toEqual([]);
});

/** 3000 pixels wide, drawn by the browser. */
const large = async (page: Page) =>
  Buffer.from(
    await page.evaluate(() => {
      const canvas = document.createElement('canvas');
      canvas.width = 3000;
      canvas.height = 1000;
      canvas.getContext('2d')!.fillRect(0, 0, 1500, 1000);
      return canvas.toDataURL('image/png').split(',')[1]!;
    }),
    'base64',
  );

test('says so when the phone has made no backup; a new code ends the old one', async ({ page }) => {
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  await page.getByRole('link', { name: 'Photos' }).click();
  await unlock(page, 'ABC123-K7M2-Q9XP-4HTR-W8ZN');
  await expect(page.getByText('your phone hasn’t backed up the key')).toBeVisible();
  const old = await makePhotoKey(ben, coupleId);
  await makePhotoKey(ben, coupleId);
  await unlock(page, old.code);
  await expect(page.getByText('That code doesn’t open your photos.')).toBeVisible();
});

test('a photo swapped for one that is not encrypted is not shown', async ({ page }) => {
  const phone = await makePhotoKey(ben, coupleId);
  const path = `couples/${coupleId}/timeline/m_2_0.jpg`;
  await signIn(page, ana);
  await heading(page, 'Our Quiet Year');
  must(await ben.phone.storage.from('timeline').upload(path, await page.screenshot(), { contentType: 'image/png' }));
  must(await ben.phone.from('timeline_items').insert({ couple_id: coupleId, title: 'Swapped', date: '2026-03-01T08:30:00Z', network_image_url: path, photo_urls: [path] }));
  await page.getByRole('link', { name: 'Photos' }).click();
  await unlock(page, phone.code);
  await expect(page.getByRole('img', { name: 'Swapped. This photo can’t be opened.' })).toBeVisible();
});

test('an outsider gets neither the backup nor the files', async () => {
  const phone = await makePhotoKey(ben, coupleId);
  const path = `couples/${coupleId}/timeline/m_3_0.jpg`;
  await phone.upload(path, new Uint8Array([1, 2, 3]));
  const cara = await signUp('Cara');
  expect(must(await cara.phone.rpc('get_couple_key_backup')).data).toBeNull();
  expect((await cara.phone.storage.from('timeline').download(path)).error).not.toBeNull();
  // A type the bucket takes, so that it is the access rule that refuses.
  const planted = await cara.phone.storage.from('timeline').upload(`couples/${coupleId}/timeline/x.jpg`, Buffer.from('x'), { contentType: 'image/png' });
  expect(planted.error?.message).toContain('row-level security');
});

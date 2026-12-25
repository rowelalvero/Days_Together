import { argon2id } from 'hash-wasm';
import { expect, test, vi } from 'vitest';
import { argonCost, decryptPhoto, encryptPhoto, openKeyBackup, secretOf, type DeriveKey } from './encryption';
import { storedPath } from './photo';

// Made by the phone's own CoupleKeyBackup and PhotoEncryptionService, with a throwaway key.
const phone = {
  coupleId: '7d0c1f6e-0000-4000-8000-000000000001',
  recoveryCode: 'ABC123-K7M2-Q9XP-4HTR-W8ZN',
  backup:
    '{"v":1,"kdf":"argon2id","m":19456,"t":2,"p":1,"salt":"xjXnf+bBepniBAGFK2DJMQ==","nonce":"W1dP01YzZnxQWrPN","ct":"IhTQzVfrUGxFsGiiBD0UeE4TXTknaY0iPw0T8yUCCJg=","mac":"hYOsnz4cZme/WcJphHg4oQ=="}',
};
const photo = Uint8Array.from(atob('RDRODAw3o2cBsI0vBW3Y1wQ+BiVUVyLlKtNuPzuGpjinHKG6SS5NhsNvE3PUwOvfy3Y='), (c) => c.charCodeAt(0));
const derive: DeriveKey = async (password, salt) => new Uint8Array(await argon2id({ password, salt, ...argonCost, outputType: 'binary' }));
const change = (field: string, value: unknown) => ({ ...phone, backup: JSON.stringify({ ...JSON.parse(phone.backup), [field]: value }) });

test("opens the phone's backup and photo, with a key no script can read", async () => {
  const key = await openKeyBackup({ ...phone, recoveryCode: ' abc123-k7m2-q9xp-4htr-w8zn ' }, derive);
  expect(new TextDecoder().decode(await decryptPhoto(key!, photo))).toBe('a photo from the phone');
  expect(key!.extractable).toBe(false);
  await expect(crypto.subtle.exportKey('raw', key!)).rejects.toThrow();

  // And what the web makes has the phone's form: nonce, ciphertext, tag; a new nonce each time.
  const [one, two] = [await encryptPhoto(key!, new Uint8Array([1, 2, 3])), await encryptPhoto(key!, new Uint8Array([1, 2, 3]))];
  expect(one).toHaveLength(12 + 3 + 16);
  expect(one.slice(0, 12)).not.toEqual(two.slice(0, 12));
  expect(await decryptPhoto(key!, one)).toEqual(new Uint8Array([1, 2, 3]));
});

test('refuses a photo that was altered, cut short or never encrypted', async () => {
  const key = (await openKeyBackup(phone, derive))!;
  const altered = photo.slice();
  altered[20]! ^= 1;
  for (const bytes of [altered, photo.slice(0, -1), new Uint8Array([0xff, 0xd8, 0xff]), new Uint8Array()]) {
    await expect(decryptPhoto(key, bytes)).rejects.toThrow();
  }
});

test("a wrong code, another couple's backup or an altered one opens nothing", async () => {
  expect(await openKeyBackup({ ...phone, recoveryCode: 'ABC123-K7M2-Q9XP-4HTR-W8ZM' }, derive)).toBeNull();
  expect(await openKeyBackup({ ...phone, coupleId: '7d0c1f6e-0000-4000-8000-000000000002' }, derive)).toBeNull();
  expect(await openKeyBackup(change('mac', 'AAAAAAAAAAAAAAAAAAAAAA=='), derive)).toBeNull();
});

test('the backup cannot choose its own cost, and a malformed one is not worked on', async () => {
  const never = vi.fn(derive);
  for (const sealed of [change('m', 8), change('t', 1), change('v', 2), change('kdf', 'none'), change('ct', 'AAAA'), change('salt', '!'), { ...phone, backup: 'x' }, { ...phone, backup: 'null' }]) {
    expect(await openKeyBackup(sealed, never)).toBeNull();
  }
  expect(await openKeyBackup({ ...phone, recoveryCode: 'ABC123' }, never)).toBeNull();
  expect(never).not.toHaveBeenCalled();
});

test('failing to compute is not the same as a wrong code', async () => {
  await expect(openKeyBackup(phone, () => Promise.reject(new Error('no WebAssembly')))).rejects.toThrow('no WebAssembly');
});

test("a recovery code's shape, as the phone checks it", () => {
  expect(secretOf('ABC123-K7M2Q9XP4HTRW8ZN')).toBe('K7M2Q9XP4HTRW8ZN');
  for (const bad of ['', 'ABC123', 'ABC123-SHORT', '-K7M2Q9XP4HTRW8ZN', 'ABC123-K7M2-Q9XP-4HTR-W8Z!']) expect(secretOf(bad)).toBeNull();
});

test('only the couple’s own stored photos have a path', () => {
  const path = 'couples/c1/timeline/a b.jpg';
  for (const ref of [path, `/${path}`, `timeline/${path}`, `${path}?t=1`, 'https://x.supabase.co/storage/v1/object/public/timeline/couples/c1/timeline/a%20b.jpg?t=1']) {
    expect(storedPath('timeline', ref)).toBe(path);
  }
  for (const ref of ['', '/data/user/0/app/photo.jpg', 'https://lh3.googleusercontent.com/a/x', 'https://x.supabase.co/storage/v1/object/public/avatars/couples/c1/a.jpg']) {
    expect(storedPath('timeline', ref)).toBeNull();
  }
});

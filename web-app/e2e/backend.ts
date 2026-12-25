import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { argon2id } from 'hash-wasm';

// A local stack only: this signs up throwaway users.
const url = process.env.E2E_SUPABASE_URL;
const key = process.env.E2E_SUPABASE_ANON_KEY;
const mail = process.env.E2E_MAIL_URL ?? 'http://127.0.0.1:54324';

/** False skips the tests that need a server. CI must never skip them quietly. */
export const hasBackend = !!url && !!key;
if (process.env.CI && !hasBackend) throw new Error('Set E2E_SUPABASE_URL and E2E_SUPABASE_ANON_KEY');
if (url && !/^http:\/\/(127\.0\.0\.1|localhost):/.test(url)) throw new Error('E2E_SUPABASE_URL must be a local stack');

/** Someone with their own signed-in client, standing for their phone. */
export interface Person {
  id: string;
  email: string;
  password: string;
  phone: SupabaseClient;
}

export function must<T extends { error: unknown }>(result: T): T {
  if (result.error) throw result.error;
  return result;
}

/** A client with the public key and no account. */
export const visitor = () => createClient(url!, key!, { auth: { persistSession: false, autoRefreshToken: false } });

export async function signUp(name: string): Promise<Person> {
  const phone = visitor();
  const email = `${name.toLowerCase()}-${crypto.randomUUID().slice(0, 8)}@e2e.local`;
  const password = 'e2e-password-1';
  const { data } = must(await phone.auth.signUp({ email, password }));
  const id = data.user!.id;
  must(await phone.from('users').update({ display_name: name }).eq('id', id));
  return { id, email, password, phone };
}

/** Whether the server still honours this session. Uses it up. */
export async function sessionIsAlive(refresh_token: string): Promise<boolean> {
  return !(await visitor().auth.refreshSession({ refresh_token })).error;
}

/** Pairs two people through the phone's own calls and finishes their setup. Gives the couple's id. */
export async function pair(a: Person, b: Person, title: string): Promise<string> {
  const space = must(await a.phone.rpc('create_relationship_workspace')).data;
  must(await b.phone.rpc('join_relationship_with_code', { p_pairing_code: space.pairing_code }));
  must(await a.phone.from('couples').update({ story_title: title }).eq('id', space.couple_id));
  for (const { phone, id } of [a, b]) {
    must(await phone.from('users').update({ onboarded_couple_id: space.couple_id }).eq('id', id));
  }
  return space.couple_id;
}

/** The link in the newest email to this address, from the stack's mail catcher. */
export async function resetLink(email: string): Promise<string | undefined> {
  const found = await (await fetch(`${mail}/api/v1/search?query=${encodeURIComponent(`to:${email}`)}`)).json();
  if (!found.messages?.[0]) return undefined;
  const { HTML } = await (await fetch(`${mail}/api/v1/message/${found.messages[0].ID}`)).json();
  return /href="([^"]*\/verify[^"]*)"/.exec(HTML)?.[1]?.replaceAll('&amp;', '&');
}

const base64 = (bytes: Uint8Array) => Buffer.from(bytes).toString('base64');

/** What the phone does once it is paired: makes the photo key, and backs it up under a new recovery code. */
export async function makePhotoKey(person: Person, coupleId: string) {
  const { recovery_code: code } = must(await person.phone.rpc('regenerate_recovery_code')).data;
  const [lookup, ...groups] = code.split('-');
  const [salt, nonce, raw] = [16, 12, 32].map((n) => crypto.getRandomValues(new Uint8Array(n)));
  const cost = { iterations: 2, parallelism: 1, memorySize: 19456, hashLength: 32, outputType: 'binary' } as const;
  const wrapping = await crypto.subtle.importKey('raw', new Uint8Array(await argon2id({ password: groups.join(''), salt: salt!, ...cost })), 'AES-GCM', false, ['encrypt']);
  const additionalData = new TextEncoder().encode(`days-together/couple-key-backup/v1|${coupleId}`);
  const sealed = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv: nonce!, additionalData }, wrapping, raw!));
  const backup = JSON.stringify({ v: 1, kdf: 'argon2id', m: 19456, t: 2, p: 1, salt: base64(salt!), nonce: base64(nonce!), ct: base64(sealed.slice(0, 32)), mac: base64(sealed.slice(32)) });
  if (must(await person.phone.rpc('store_couple_key_backup', { p_lookup_key: lookup, p_backup: backup })).data !== true) throw new Error('backup refused');
  const key = await crypto.subtle.importKey('raw', raw!, 'AES-GCM', false, ['encrypt', 'decrypt']);
  return {
    code: code as string,
    async upload(path: string, photo: Uint8Array<ArrayBuffer>) {
      const iv = crypto.getRandomValues(new Uint8Array(12));
      const body = Buffer.concat([iv, new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, photo))]);
      must(await person.phone.storage.from('timeline').upload(path, body, { contentType: 'application/octet-stream' }));
    },
    async open(path: string, bucket = 'timeline') {
      const stored = new Uint8Array(await must(await person.phone.storage.from(bucket).download(path)).data!.arrayBuffer());
      return Buffer.from(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: stored.slice(0, 12) }, key, stored.slice(12)));
    },
  };
}

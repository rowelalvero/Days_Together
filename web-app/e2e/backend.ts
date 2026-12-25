import { createClient, type SupabaseClient } from '@supabase/supabase-js';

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

function must<T extends { error: unknown }>(result: T): T {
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

/** Pairs two people through the phone's own calls and finishes their setup. */
export async function pair(a: Person, b: Person, title: string) {
  const space = must(await a.phone.rpc('create_relationship_workspace')).data;
  must(await b.phone.rpc('join_relationship_with_code', { p_pairing_code: space.pairing_code }));
  must(await a.phone.from('couples').update({ story_title: title }).eq('id', space.couple_id));
  for (const { phone, id } of [a, b]) {
    must(await phone.from('users').update({ onboarded_couple_id: space.couple_id }).eq('id', id));
  }
}

/** The link in the newest email to this address, from the stack's mail catcher. */
export async function resetLink(email: string): Promise<string | undefined> {
  const found = await (await fetch(`${mail}/api/v1/search?query=${encodeURIComponent(`to:${email}`)}`)).json();
  if (!found.messages?.[0]) return undefined;
  const { HTML } = await (await fetch(`${mail}/api/v1/message/${found.messages[0].ID}`)).json();
  return /href="([^"]*\/verify[^"]*)"/.exec(HTML)?.[1]?.replaceAll('&amp;', '&');
}

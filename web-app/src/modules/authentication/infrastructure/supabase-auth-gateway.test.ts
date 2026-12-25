import { createClient } from '@supabase/supabase-js';
import { expect, test, vi } from 'vitest';
import { AppError } from '@/core/errors/app-error';
import { SupabaseAuthGateway } from './supabase-auth-gateway';

/** A real client with a stored session and a scripted server. */
function signedIn(respond: (url: string) => Response) {
  const session = {
    access_token: `h.${btoa(JSON.stringify({ exp: 4102444800, sub: 'u1' }))}.s`, refresh_token: 'r', token_type: 'bearer',
    expires_in: 3600, expires_at: 4102444800, user: { id: 'u1' },
  };
  const store = new Map([['s', JSON.stringify(session)]]);
  const fetch = vi.fn(async (input: RequestInfo | URL) => respond(String(input)));
  const client = createClient('http://db.test', 'anon', {
    global: { fetch },
    auth: {
      storageKey: 's', autoRefreshToken: false,
      storage: { getItem: (k) => store.get(k) ?? null, setItem: (k, v) => void store.set(k, v), removeItem: (k) => void store.delete(k) },
    },
  });
  return { gateway: new SupabaseAuthGateway(client), fetch, store };
}

test('sign-out ends only this session', async () => {
  const { gateway, fetch, store } = signedIn(() => new Response(null, { status: 204 }));
  await gateway.signOut();
  expect(String(fetch.mock.calls[0]?.[0])).toBe('http://db.test/auth/v1/logout?scope=local');
  expect(store.has('s')).toBe(false);
});

test('the current user comes from the server', async () => {
  const { gateway } = signedIn(() => Response.json({ id: 'u1', email: 'a@test.local' }));
  expect(await gateway.currentUser()).toEqual({ id: 'u1', email: 'a@test.local' });
});

test('no session, or one the server refuses, means signed out', async () => {
  const none = new SupabaseAuthGateway(createClient('http://db.test', 'anon', { auth: { persistSession: false } }));
  expect(await none.currentUser()).toBeNull();
  for (const code of ['session_not_found', 'bad_jwt', 'user_not_found']) {
    // The server sends this header; auth-js ignores `code` without it.
    const headers = { 'X-Supabase-Api-Version': '2024-01-01' };
    const refused = signedIn(() => Response.json({ code, message: 'x' }, { status: 403, headers }));
    expect(await refused.gateway.currentUser(), code).toBeNull();
  }
});

test('an unreachable server is an error, not a sign-out', async () => {
  const { gateway } = signedIn(() => { throw new TypeError('fetch failed'); });
  await expect(gateway.currentUser()).rejects.toMatchObject({ kind: 'offline' });
});

/** A refusal as the server words it; auth-js ignores `code` without the header. */
const refusal = (body: object, status: number) => () =>
  Response.json({ message: 'x', ...body }, { status, headers: { 'X-Supabase-Api-Version': '2024-01-01' } });

test('asking for a link tells the server where to return', async () => {
  const { gateway, fetch } = signedIn(() => Response.json({}));
  await gateway.sendPasswordReset('a@test.local', 'http://web.test/auth/reset');
  const [url, init] = fetch.mock.calls[0] as unknown as [string, RequestInit];
  expect(String(url)).toBe('http://db.test/auth/v1/recover?redirect_to=http%3A%2F%2Fweb.test%2Fauth%2Freset');
  expect(JSON.parse(String(init.body))).toMatchObject({ email: 'a@test.local' });
});

test('a reset link is refused without the browser that asked for it', async () => {
  const { gateway, store } = signedIn(refusal({ code: 'bad_code_verifier' }, 400));
  const before = store.get('s');
  await expect(gateway.openPasswordReset('code')).rejects.toBeInstanceOf(AppError);
  expect(store.get('s')).toBe(before);
});

test('a sign-out the server never hears of still ends it here, and is reported as failed', async () => {
  const { gateway, store } = signedIn(() => { throw new TypeError('fetch failed'); });
  await expect(gateway.signOut()).rejects.toMatchObject({ kind: 'offline' });
  expect(store.has('s')).toBe(false);
});

test('refusals keep the code the screens explain', async () => {
  const wrong = signedIn(refusal({ code: 'invalid_credentials' }, 400));
  await expect(wrong.gateway.signIn('a@test.local', 'x')).rejects.toMatchObject({ kind: 'invalid', code: 'invalid_credentials' });
  const leaked = signedIn(refusal({ code: 'weak_password', weak_password: { reasons: ['pwned'] } }, 422));
  await expect(leaked.gateway.setNewPassword('password')).rejects.toMatchObject({ code: 'pwned_password' });
  const short = signedIn(refusal({ code: 'weak_password', weak_password: { reasons: ['length'] } }, 422));
  await expect(short.gateway.setNewPassword('x')).rejects.toMatchObject({ code: 'weak_password' });
});

test('a sign-out elsewhere is reported, this page\'s own is not', async () => {
  const ended = signedIn(refusal({ code: 'session_not_found' }, 403));
  const own = signedIn(() => new Response(null, { status: 204 }));
  const seen = { ended: [] as (string | null)[], own: [] as (string | null)[] };
  const stop = [ended.gateway.onUserChange((id) => seen.ended.push(id)), own.gateway.onUserChange((id) => seen.own.push(id))];
  await new Promise((r) => setTimeout(r));
  expect([...seen.ended, ...seen.own]).not.toContain(null);
  // The server says the session is gone, so the library drops it.
  await ended.gateway.currentUser();
  await own.gateway.signOut();
  expect(seen.ended.at(-1)).toBeNull();
  expect(seen.own).not.toContain(null);
  stop.forEach((end) => end());
});

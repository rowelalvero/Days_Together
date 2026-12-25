import { createClient } from '@supabase/supabase-js';
import { expect, test, vi } from 'vitest';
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

import { NextRequest, NextResponse } from 'next/server';
import { afterEach, expect, test, vi } from 'vitest';
import { sessionCookieOptions } from './cookie-options';
import { refreshSession } from './refresh-session';

const config = { supabaseUrl: 'http://db.test', supabaseAnonKey: 'anon' };
const cookie = 'sb-db-auth-token';
const session = (token: string, expires_at: number) => ({
  access_token: `h.${btoa(JSON.stringify({ exp: expires_at, sub: 'u1' }))}.${token}`,
  refresh_token: `r-${token}`, token_type: 'bearer', expires_in: 3600, expires_at, user: { id: 'u1' },
});
const encode = (s: object) => `base64-${Buffer.from(JSON.stringify(s)).toString('base64url')}`;
const decode = (value = '') => JSON.parse(Buffer.from(value.slice('base64-'.length), 'base64url').toString());
const farAway = 4102444800;

/** Runs one request through the renewal, with the server scripted. */
async function visit(cookies: Record<string, string>, respond: () => Response, headers: Record<string, string> = {}) {
  const fetch = vi.fn(async () => respond());
  vi.stubGlobal('fetch', fetch);
  const request = new NextRequest('http://web.test/home', {
    headers: { ...headers, cookie: Object.entries(cookies).map(([k, v]) => `${k}=${v}`).join('; ') },
  });
  const carry = await refreshSession(request, config);
  const response = NextResponse.next();
  carry(response);
  return { fetch, request, response };
}
afterEach(() => {
  vi.unstubAllGlobals();
  vi.useRealTimers();
});

test('an expired session is renewed for this request and for the browser', async () => {
  const { request, response } = await visit(
    { [cookie]: encode(session('old', 1000000000)) },
    () => Response.json(session('new', farAway)),
    { 'x-forwarded-proto': 'https' },
  );
  expect(decode(request.cookies.get(cookie)?.value).refresh_token).toBe('r-new');
  expect(decode(response.cookies.get(cookie)?.value).refresh_token).toBe('r-new');
  expect(response.cookies.get(cookie)).toMatchObject({ secure: true, sameSite: 'lax' });
  expect(response.headers.get('cache-control')).toContain('no-store');
});

test('a session still valid, or none at all, asks nothing and writes nothing', async () => {
  for (const cookies of [{ [cookie]: encode(session('ok', farAway)) }, {}, { theme: 'dark' }]) {
    const { fetch, response } = await visit(cookies as Record<string, string>, () => Response.error());
    expect(fetch).not.toHaveBeenCalled();
    expect(response.headers.getSetCookie()).toEqual([]);
  }
});

test('a session the server refuses to renew is removed', async () => {
  vi.spyOn(console, 'error').mockImplementation(() => {});
  const { response } = await visit({ [cookie]: encode(session('old', 1000000000)) }, () =>
    Response.json({ code: 'refresh_token_not_found', message: 'x' }, { status: 400, headers: { 'X-Supabase-Api-Version': '2024-01-01' } }),
  );
  expect(response.cookies.get(cookie)).toMatchObject({ value: '', maxAge: 0 });
});

test('an outage gives up in time and signs nobody out', async () => {
  vi.useFakeTimers({ now: Date.UTC(2026, 0, 1) });
  const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
  const old = encode(session('old', 1000000000));
  const visiting = visit({ [cookie]: old }, () => { throw new TypeError('fetch failed'); });
  await vi.advanceTimersByTimeAsync(5000);
  const { request, response } = await visiting;
  expect(request.cookies.get(cookie)?.value).toBe(old);
  expect(response.headers.getSetCookie()).toEqual([]);
  expect(String(warn.mock.calls[0]?.[0])).toContain('auth.renewal_failed');
});

test.each([
  ['https', true], ['https:', true], ['https,http', true],
  ['http', false], ['http:', false], ['', false], [null, false], [undefined, false],
])('a visitor over %s has Secure cookies: %s', (protocol, secure) => {
  expect(sessionCookieOptions(protocol)).toEqual({ secure });
});

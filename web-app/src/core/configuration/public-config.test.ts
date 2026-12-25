import { expect, test } from 'vitest';
import { loadPublicConfig } from './public-config';

const jwt = (role: string) => `h.${btoa(JSON.stringify({ role }))}.s`;
const env = (key?: string) => ({ SUPABASE_URL: 'https://x.supabase.co', SUPABASE_ANON_KEY: key });

test('accepts the public key in both formats', () => {
  expect(loadPublicConfig(env(jwt('anon'))).supabaseUrl).toBe('https://x.supabase.co');
  expect(() => loadPublicConfig(env('sb_publishable_abc'))).not.toThrow();
});

test.each([jwt('service_role'), ['sb', 'secret', 'abc'].join('_')])('refuses a secret key without printing it', (key) => {
  expect(() => loadPublicConfig(env(key))).toThrow(/secret key/);
  expect(() => loadPublicConfig(env(key))).not.toThrow(key);
});

test('refuses missing or malformed values', () => {
  expect(() => loadPublicConfig({})).toThrow(/supabaseUrl/);
  expect(() => loadPublicConfig({ ...env('k'), SUPABASE_URL: 'javascript:alert(1)' })).toThrow(/supabaseUrl/);
});

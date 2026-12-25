import { expect, test } from 'vitest';
import { contentSecurityPolicy } from './content-security-policy';

test('production allows only nonced scripts and this Supabase project', () => {
  const csp = contentSecurityPolicy({ nonce: 'n1', supabaseUrl: 'https://x.supabase.co/', isDev: false });
  expect(csp).not.toMatch(/unsafe/);
  expect(csp).toContain("script-src 'self' 'nonce-n1' 'strict-dynamic';");
  expect(csp).toContain("connect-src 'self' https://x.supabase.co wss://x.supabase.co;");
  expect(csp).toContain("frame-ancestors 'none'");
});

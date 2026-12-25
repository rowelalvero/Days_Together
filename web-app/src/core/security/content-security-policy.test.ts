import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { expect, test } from 'vitest';
import { contentSecurityPolicy } from './content-security-policy';

test('production allows only nonced scripts and this Supabase project', () => {
  const csp = contentSecurityPolicy({ nonce: 'n1', supabaseUrl: 'https://x.supabase.co/', isDev: false });
  expect(csp).not.toMatch(/unsafe/);
  expect(csp).toContain("script-src 'self' 'nonce-n1' 'strict-dynamic';");
  expect(csp).toContain("connect-src 'self' https://x.supabase.co wss://x.supabase.co;");
  expect(csp).toContain("frame-ancestors 'none'");
});

test('the allowed stylesheet is the one the installed Sonner injects', () => {
  const source = readFileSync(new URL('../../../node_modules/sonner/dist/index.mjs', import.meta.url), 'utf8');
  const css = JSON.parse(/__insertCSS\(("(?:[^"\\]|\\.)*")\)/.exec(source)?.[1] ?? '""');
  expect(css.length).toBeGreaterThan(1000);
  const hash = createHash('sha256').update(css).digest('base64');
  expect(contentSecurityPolicy({ nonce: 'n', supabaseUrl: 'https://x.supabase.co', isDev: false })).toContain(`'sha256-${hash}'`);
});

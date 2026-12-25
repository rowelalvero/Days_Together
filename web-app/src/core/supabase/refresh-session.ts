import { createServerClient, type SetAllCookies } from '@supabase/ssr';
import type { NextRequest, NextResponse } from 'next/server';
import type { PublicConfig } from '@/core/configuration/public-config';
import { toAppError } from '@/core/errors/app-error';
import { withDeadline } from '@/core/errors/deadline';
import { log } from '@/core/logging/logger';
import { sessionCookieOptions } from './cookie-options';

/**
 * Renews an expired session before the page renders: Server Components can't
 * write cookies, so a token renewed there would be lost. It proves nothing
 * about the user; each page's guard asks the server.
 *
 * Updates the request's cookies, and returns what the response must carry.
 */
export async function refreshSession(request: NextRequest, config: PublicConfig) {
  const written: Parameters<SetAllCookies>[0] = [];
  const noStore: Record<string, string> = {};
  const supabase = createServerClient(config.supabaseUrl, config.supabaseAnonKey, {
    cookieOptions: sessionCookieOptions(request.headers.get('x-forwarded-proto')),
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (cookies, headers) => {
        for (const { name, value } of cookies) request.cookies.set(name, value);
        written.push(...cookies);
        Object.assign(noStore, headers);
      },
    },
  });
  try {
    await withDeadline(supabase.auth.getSession());
  } catch (error) {
    // The session stays as it was; the page's guard fails and says so.
    const { kind, code } = toAppError(error);
    log('warn', 'auth.renewal_failed', { kind, code });
  }

  return (response: NextResponse) => {
    for (const { name, value, options } of written) response.cookies.set(name, value, options);
    for (const [name, value] of Object.entries(noStore)) response.headers.set(name, value);
  };
}

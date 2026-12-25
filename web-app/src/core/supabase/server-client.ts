import 'server-only';
import { createServerClient } from '@supabase/ssr';
import { cookies, headers } from 'next/headers';
import type { PublicConfig } from '@/core/configuration/public-config';
import { sessionCookieOptions } from './cookie-options';

/** One per request: it carries that request's session. */
export async function createServerSupabase(config: PublicConfig) {
  const store = await cookies();
  return createServerClient(config.supabaseUrl, config.supabaseAnonKey, {
    cookieOptions: sessionCookieOptions((await headers()).get('x-forwarded-proto')),
    cookies: {
      getAll: () => store.getAll(),
      setAll: (toSet) => {
        try {
          for (const { name, value, options } of toSet) store.set(name, value, options);
        } catch {
          // Server Components can't write cookies; route handlers can. The
          // proxy has already renewed the session by then.
        }
      },
    },
  });
}

import 'server-only';
import { createServerClient } from '@supabase/ssr';
import { cookies } from 'next/headers';
import type { PublicConfig } from '@/core/configuration/public-config';

/** One per request: it carries that request's session. */
export async function createServerSupabase(config: PublicConfig) {
  const store = await cookies();
  return createServerClient(config.supabaseUrl, config.supabaseAnonKey, {
    cookies: {
      getAll: () => store.getAll(),
      setAll: (toSet) => {
        try {
          for (const { name, value, options } of toSet) store.set(name, value, options);
        } catch {
          // Server Components can't write cookies; route handlers and actions can.
        }
      },
    },
  });
}

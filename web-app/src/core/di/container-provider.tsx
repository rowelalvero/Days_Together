'use client';

import { createBrowserClient } from '@supabase/ssr';
import { createContext, use, useState, type ReactNode } from 'react';
import type { PublicConfig } from '@/core/configuration/public-config';
import { HttpPartnerNotifier } from '@/core/notifications/http-partner-notifier';
import { sessionCookieOptions } from '@/core/supabase/cookie-options';
import { createContainer, type Container } from './container';

/** Tests provide their own container through this. */
export const ContainerContext = createContext<Container | null>(null);

export function ContainerProvider({ config, children }: { config: PublicConfig; children: ReactNode }) {
  const [container] = useState(() =>
    createContainer({
      notices: new HttpPartnerNotifier(),
      supabase: createBrowserClient(config.supabaseUrl, config.supabaseAnonKey, {
        cookieOptions: sessionCookieOptions(typeof window === 'undefined' ? null : window.location.protocol),
        // Only /auth/reset turns a link into a session, never any page with ?code=.
        auth: { detectSessionInUrl: false },
      }),
    }),
  );
  return <ContainerContext value={container}>{children}</ContainerContext>;
}

export function useContainer(): Container {
  const container = use(ContainerContext);
  if (!container) throw new Error('useContainer needs a ContainerProvider above it');
  return container;
}

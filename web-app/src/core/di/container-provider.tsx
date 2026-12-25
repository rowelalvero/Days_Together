'use client';

import { createBrowserClient } from '@supabase/ssr';
import { createContext, use, useState, type ReactNode } from 'react';
import type { PublicConfig } from '@/core/configuration/public-config';
import { createContainer, type Container } from './container';

/** Tests provide their own container through this. */
export const ContainerContext = createContext<Container | null>(null);

export function ContainerProvider({ config, children }: { config: PublicConfig; children: ReactNode }) {
  const [container] = useState(() =>
    createContainer({ supabase: createBrowserClient(config.supabaseUrl, config.supabaseAnonKey) }),
  );
  return <ContainerContext value={container}>{children}</ContainerContext>;
}

export function useContainer(): Container {
  const container = use(ContainerContext);
  if (!container) throw new Error('useContainer needs a ContainerProvider above it');
  return container;
}

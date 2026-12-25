'use client';

import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { useState, type ReactNode } from 'react';
import { AppError } from '@/core/errors/app-error';

/** Exported for tests, which want failures at once. */
export const createQueryClient = (retries = 2) =>
  new QueryClient({
    defaultOptions: {
      // `always`: a paused request would leave a button on "Saving…" while offline.
      queries: {
        networkMode: 'always',
        retry: (count, error) => count < retries && (!(error instanceof AppError) || ['offline', 'unexpected'].includes(error.kind)),
      },
      mutations: { networkMode: 'always' },
    },
  });

/** Lives as long as the page. A new session loads the page in full, so it never sees the last one's data. */
export function QueryProvider({ children }: { children: ReactNode }) {
  const [client] = useState(() => createQueryClient());
  return <QueryClientProvider client={client}>{children}</QueryClientProvider>;
}

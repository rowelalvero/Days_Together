'use client';

import { useEffect } from 'react';
import { log } from '@/core/logging/logger';

export default function ErrorPage({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => log('error', 'page.failed', { digest: error.digest }), [error]);
  return (
    <main>
      <h1>Something went wrong</h1>
      <p>This page could not be shown.</p>
      <button type="button" onClick={reset}>Try again</button>
    </main>
  );
}

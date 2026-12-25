'use client';

import { useEffect } from 'react';
import { log } from '@/core/logging/logger';
import { Button } from '@/shared/components/ui/button';

export default function ErrorPage({ error, retry }: { error: Error & { digest?: string }; retry: () => void }) {
  useEffect(() => log('error', 'page.failed', { digest: error.digest }), [error]);
  return (
    <main className="mx-auto grid min-h-dvh max-w-4xl content-center justify-items-start px-4 md:px-10">
      <h1 className="font-serif text-display font-medium">Something went wrong</h1>
      <p className="mt-2 mb-6 text-muted-foreground">This page could not be shown.</p>
      <Button onClick={() => retry()}>Try again</Button>
    </main>
  );
}

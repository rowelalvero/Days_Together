'use client';

import { useEffect } from 'react';
import { useContainer } from '@/core/di/container-provider';
import { startOver } from '@/core/session/start-over';

/** Leaves the page when its user signs out or changes, in this tab or another. */
export function SessionWatcher({ userId }: { userId: string }) {
  const { auth } = useContainer();
  useEffect(
    () =>
      auth.onUserChange((current) => {
        if (current !== userId) startOver('/');
      }),
    [auth, userId],
  );
  return null;
}

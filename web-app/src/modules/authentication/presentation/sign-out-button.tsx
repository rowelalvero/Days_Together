'use client';

import { useState } from 'react';
import { useContainer } from '@/core/di/container-provider';
import { toAppError } from '@/core/errors/app-error';
import { log } from '@/core/logging/logger';
import { startOver } from '@/core/session/start-over';
import { Button } from '@/shared/components/ui/button';

export function SignOutButton() {
  const { auth } = useContainer();
  const [pending, setPending] = useState(false);

  async function signOut() {
    setPending(true);
    try {
      await auth.signOut();
    } catch (error) {
      // This browser's session is removed before the server is told.
      const { kind, code } = toAppError(error);
      log('warn', 'auth.sign_out_not_confirmed', { kind, code });
    }
    startOver('/sign-in');
  }

  return (
    <Button variant="outline" disabled={pending} onClick={signOut}>
      {pending ? 'Signing out…' : 'Sign out'}
    </Button>
  );
}

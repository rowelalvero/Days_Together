import type { ReactNode } from 'react';
import { requireStage } from '@/core/session/session';
import { SessionWatcher } from '@/modules/authentication';
import { AppShell } from '@/shared/components/app-shell';

/** The shared space. Each page still calls requireStage itself. */
export default async function SpaceLayout({ children }: { children: ReactNode }) {
  const { user, workspace } = await requireStage('ready');
  return (
    <AppShell title={workspace.title || 'Our Story'}>
      <SessionWatcher userId={user.id} />
      {children}
    </AppShell>
  );
}

import type { ReactNode } from 'react';
import { requireStage } from '@/core/session/session';
import { QueryProvider } from '@/core/query/query-provider';
import { LiveProvider } from '@/core/realtime/live-provider';
import { SessionWatcher } from '@/modules/authentication';
import { PhotoProvider } from '@/modules/photos';
import { AppShell } from '@/shared/components/app-shell';

/** The shared space. Each page still calls requireStage itself. */
export default async function SpaceLayout({ children }: { children: ReactNode }) {
  const { user, workspace } = await requireStage('ready');
  return (
    <AppShell title={workspace.title || 'Our Story'}>
      <SessionWatcher userId={user.id} />
      <QueryProvider>
        <LiveProvider userId={user.id} coupleId={workspace.id}>
          <PhotoProvider userId={user.id} coupleId={workspace.id}>
            {children}
          </PhotoProvider>
        </LiveProvider>
      </QueryProvider>
    </AppShell>
  );
}

import 'server-only';
import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { cache } from 'react';
import { getServerContainer } from '@/core/di/server-container';
import { withDeadline } from '@/core/errors/deadline';
import type { AuthUser } from '@/modules/authentication';
import type { Workspace } from '@/modules/workspace';
import { recoveryCookie } from './start-over';

/** Where a visitor stands. The phone's `computeSessionStage`, less the setup steps only it has. */
type Session =
  | { stage: 'signed-out' }
  | { stage: 'new-password'; user: AuthUser }
  /** No couple, or the phone's setup is unfinished. */
  | { stage: 'setup'; user: AuthUser }
  | { stage: 'ready'; user: AuthUser; workspace: Workspace };

const homes: Record<Session['stage'], string> = {
  'signed-out': '/sign-in',
  'new-password': '/reset-password',
  setup: '/setup',
  ready: '/home',
};

const getSession = cache(() => withDeadline(loadSession()));

async function loadSession(): Promise<Session> {
  const { auth, workspace } = await getServerContainer();
  const user = await auth.currentUser();
  if (!user) return { stage: 'signed-out' };
  if ((await cookies()).has(recoveryCookie)) return { stage: 'new-password', user };
  const mine = await workspace.getMine(user.id);
  return mine?.isSetUp ? { stage: 'ready', user, workspace: mine } : { stage: 'setup', user };
}

/**
 * Every page calls this, not only its layout: a layout doesn't run again when
 * moving between pages. Sends anyone at another stage to that stage's page.
 *
 * This decides what to show. What a user may read or write is up to RLS.
 */
export async function requireStage<S extends Session['stage']>(stage: S) {
  const session = await getSession();
  if (session.stage !== stage) redirect(homes[session.stage]);
  return session as Extract<Session, { stage: S }>;
}

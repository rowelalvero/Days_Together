import { beforeEach, expect, test, vi } from 'vitest';
import type { Container } from '@/core/di/container';
import { fakeContainer } from '@/core/di/fake-container';
import type { Workspace } from '@/modules/workspace';
import { requireStage } from './session';

const request = vi.hoisted(() => ({ container: null as unknown, cookies: new Set<string>() }));
vi.mock('server-only', () => ({}));
vi.mock('next/headers', () => ({ cookies: async () => request.cookies }));
vi.mock('next/navigation', () => ({ redirect: (path: string) => { throw new Error(`to ${path}`); } }));
vi.mock('@/core/di/server-container', () => ({ getServerContainer: async () => request.container }));

const user = { id: 'a', email: 'ana@test.local' };
const space: Workspace = {
  id: 'c1', status: 'active', title: 'Us', startDate: null, isSetUp: true,
  me: { id: 'a', name: 'Ana', avatarRef: null }, partner: null,
};
const visit = (auth: Partial<Container['auth']>, mine: Workspace | null = null) => {
  request.container = fakeContainer({ auth, workspace: { getMine: async () => mine } });
};
const signedIn = { currentUser: async () => user };
beforeEach(() => request.cookies.clear());

test('each visitor lands on the page of their stage', async () => {
  visit({});
  await expect(requireStage('ready')).rejects.toThrow('to /sign-in');
  visit(signedIn);
  await expect(requireStage('ready')).rejects.toThrow('to /setup');
  visit(signedIn, { ...space, isSetUp: false });
  await expect(requireStage('ready')).rejects.toThrow('to /setup');
  visit(signedIn, space);
  await expect(requireStage('signed-out')).rejects.toThrow('to /home');
  // Still ready after the partner leaves, as on the phone.
  expect(await requireStage('ready')).toEqual({ stage: 'ready', user, workspace: space });
});

test('a reset link leads nowhere else until a password is chosen', async () => {
  request.cookies.add('password-recovery');
  visit(signedIn, space);
  await expect(requireStage('ready')).rejects.toThrow('to /reset-password');
  // The cookie alone opens nothing.
  visit({});
  await expect(requireStage('new-password')).rejects.toThrow('to /sign-in');
});

test('an unreachable server is an error, not a trip to sign-in', async () => {
  visit({ currentUser: async () => { throw new Error('offline'); } });
  await expect(requireStage('ready')).rejects.toThrow('offline');
});

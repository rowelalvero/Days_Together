import { NextRequest } from 'next/server';
import { beforeEach, expect, test, vi } from 'vitest';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { GET } from './route';

const state = vi.hoisted(() => ({ open: vi.fn(), setCookie: vi.fn() }));
vi.mock('next/headers', () => ({ cookies: async () => ({ set: state.setCookie }) }));
vi.mock('next/navigation', () => ({ redirect: (path: string) => { throw new Error(`to ${path}`); } }));
vi.mock('@/core/di/server-container', () => ({
  getServerContainer: async () => fakeContainer({ auth: { openPasswordReset: state.open } }),
}));
const visit = (query: string) => GET(new NextRequest(`http://web.test/auth/reset${query}`));
beforeEach(() => vi.resetAllMocks());

test('a good link asks for a new password and nothing else', async () => {
  await expect(visit('?code=good')).rejects.toThrow('to /reset-password');
  expect(state.open).toHaveBeenCalledWith('good');
  expect(state.setCookie).toHaveBeenCalledWith('password-recovery', '1', { path: '/', sameSite: 'lax' });
});

test('a link with no code, as an expired one arrives, opens nothing', async () => {
  for (const query of ['', '?code=', '?error=access_denied&error_code=otp_expired']) {
    await expect(visit(query)).rejects.toThrow('to /forgot-password?link=refused');
  }
  expect(state.open).not.toHaveBeenCalled();
  expect(state.setCookie).not.toHaveBeenCalled();
});

test('a code the server refuses opens nothing, and stays out of the log', async () => {
  const warn = vi.spyOn(console, 'warn').mockImplementation(() => {});
  state.open.mockRejectedValue(new AppError('unexpected', 'bad_code_verifier'));
  await expect(visit('?code=stolen-code')).rejects.toThrow('to /forgot-password?link=refused');
  expect(state.setCookie).not.toHaveBeenCalled();
  expect(String(warn.mock.calls[0]?.[0])).toContain('bad_code_verifier');
  expect(String(warn.mock.calls[0]?.[0])).not.toContain('stolen-code');
});

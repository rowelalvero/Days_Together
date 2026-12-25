import { NextRequest } from 'next/server';
import { beforeEach, expect, test, vi } from 'vitest';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { POST } from './route';

const notify = vi.hoisted(() => vi.fn());
vi.mock('@/core/di/server-container', () => ({ getServerContainer: async () => fakeContainer({ notices: { notify } }) }));
// Braces: vitest calls a function returned from here after the test.
beforeEach(() => {
  notify.mockReset().mockResolvedValue(undefined);
});

const id = '5b1f3f0e-8d0c-4b7e-9d1c-2f1f6a1b2c3d';
const send = async (body: string, type = 'application/json') =>
  (await POST(new NextRequest('http://web.test/api/partner-notice', { method: 'POST', body, headers: { 'content-type': type } }))).status;

test('passes on a known notice and its item, and nothing else', async () => {
  expect(await send(JSON.stringify({ notice: 'memoryAdded', itemId: id, title: 'my own words' }))).toBe(204);
  expect(notify).toHaveBeenCalledExactlyOnceWith('memoryAdded', id);
});

test('refuses unknown notices, odd ids, broken JSON and what a form could send', async () => {
  expect(await send(JSON.stringify({ notice: 'anything' }))).toBe(400);
  expect(await send(JSON.stringify({ notice: 'memoryAdded', itemId: '../x' }))).toBe(400);
  expect(await send('{')).toBe(400);
  expect(await send(JSON.stringify({ notice: 'memoryAdded' }), 'text/plain')).toBe(415);
  expect(notify).not.toHaveBeenCalled();
});

test('a push that fails is logged, not reported', async () => {
  const warned = vi.spyOn(console, 'warn').mockImplementation(() => {});
  notify.mockRejectedValue(new AppError('unexpected', 'push_down'));
  expect(await send(JSON.stringify({ notice: 'memoryAdded', itemId: id }))).toBe(204);
  expect(JSON.stringify(warned.mock.calls)).toContain('push_down');
  expect(JSON.stringify(warned.mock.calls)).not.toContain(id);
});

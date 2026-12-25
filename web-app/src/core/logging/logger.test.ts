import { expect, test, vi } from 'vitest';
import { AppError } from '../errors/app-error';
import { log } from './logger';

test('writes one JSON line with only the allowed fields', () => {
  const write = vi.spyOn(console, 'error').mockImplementation(() => {});
  const error = Object.assign(new AppError('forbidden', '42501'), { email: 'a@test.local', content: 'private' });
  log('error', 'memory.save_failed', error);
  const line = JSON.parse(write.mock.calls[0]?.[0]);
  expect(line).toEqual({ time: expect.any(String), level: 'error', event: 'memory.save_failed', kind: 'forbidden', code: '42501' });
});

import { expect, test } from 'vitest';
import { AppError, toAppError } from './app-error';

test.each([
  [{ code: 'RL429' }, 400, 'rate-limited'],
  [{ code: '42501' }, 403, 'forbidden'],
  [{ code: '23514' }, 400, 'invalid'],
  [{ code: 'conflict' }, 200, 'conflict'],
  [{ code: '', message: 'TypeError: fetch failed' }, 0, 'offline'],
  [{ name: 'AuthRetryableFetchError', status: 503 }, undefined, 'offline'],
  [{ code: 'something_new', status: 401 }, undefined, 'signed-out'],
  [new TypeError('bug'), undefined, 'unexpected'],
  [null, undefined, 'unexpected'],
] as const)('%o with status %s is %s', (cause, status, kind) => {
  expect(toAppError(cause, status).kind).toBe(kind);
});

test('keeps an AppError as it is, and never puts the server text in the message', () => {
  const error = new AppError('conflict');
  expect(toAppError(error)).toBe(error);
  expect(toAppError({ code: '23514', message: 'row contains a private note' }).message).toBe('invalid (23514)');
});

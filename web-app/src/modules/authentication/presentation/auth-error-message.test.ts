import { expect, test } from 'vitest';
import { AppError } from '@/core/errors/app-error';
import { authErrorMessage } from './auth-error-message';

test.each([
  [new AppError('invalid', 'invalid_credentials'), /don't match/],
  [new AppError('unexpected', 'email_not_confirmed'), /confirm your email/],
  [new AppError('invalid', 'pwned_password'), /data breach/],
  [new AppError('invalid', 'weak_password'), /at least 8/],
  [new AppError('invalid', 'same_password'), /current password/],
  [new AppError('offline'), /reach the server/],
  [new AppError('rate-limited', 'over_request_rate_limit'), /Too many attempts/],
  [new AppError('signed-out', 'session_not_found'), /session has ended/],
])('%s is explained', (error, message) => {
  expect(authErrorMessage(error)).toMatch(message);
});

test('anything else says so without showing what the server said', () => {
  for (const error of [new AppError('unexpected', 'new_code'), new Error('duplicate key: ana@test.local'), null, 'text']) {
    expect(authErrorMessage(error)).toBe('Something went wrong. Please try again.');
  }
});

import test from 'node:test';
import assert from 'node:assert/strict';
import { bearerToken, isAuthorized, timingSafeEqual } from './auth.ts';

const SERVICE = 'service-role-key';
const never = async () => {
  throw new Error('the database should not be asked');
};

test('bearerToken reads the token, and nothing else', () => {
  assert.equal(bearerToken('Bearer abc123'), 'abc123');
  assert.equal(bearerToken('bearer abc123'), 'abc123');
  assert.equal(bearerToken('Basic abc123'), null);
  assert.equal(bearerToken('Bearer '), null);
  assert.equal(bearerToken(null), null);
});

test('timingSafeEqual compares whole strings', () => {
  assert.equal(timingSafeEqual('abc', 'abc'), true);
  assert.equal(timingSafeEqual('abc', 'abd'), false);
  assert.equal(timingSafeEqual('abc', 'abcd'), false);
});

test('the service-role key is accepted without asking the database', async () => {
  assert.equal(await isAuthorized(SERVICE, SERVICE, never), true);
});

test('the cron token is accepted when the database says so', async () => {
  assert.equal(await isAuthorized('cron-token', SERVICE, async () => true), true);
  assert.equal(await isAuthorized('guess', SERVICE, async () => false), false);
});

test('no token, or a failed check, is refused', async () => {
  assert.equal(await isAuthorized(null, SERVICE, never), false);
  assert.equal(await isAuthorized('cron-token', SERVICE, never), false);
  assert.equal(await isAuthorized('cron-token', undefined, async () => true), true);
});

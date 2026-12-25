import { expect, test } from 'vitest';
import { withDeadline } from './deadline';

test('passes results and failures on, and gives up when late', async () => {
  expect(await withDeadline(Promise.resolve(1))).toBe(1);
  await expect(withDeadline(Promise.reject(new Error('own')))).rejects.toThrow('own');
  await expect(withDeadline(new Promise(() => {}), 5)).rejects.toMatchObject({ kind: 'offline' });
});

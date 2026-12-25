import { expect, test } from 'vitest';
import { toDateTimeField, toLocalIso } from './instant';

test('a date survives the trip through its field, but for the seconds', () => {
  const date = new Date(2026, 1, 3, 4, 5, 6, 7);
  expect(toDateTimeField(date)).toBe('2026-02-03T04:05');
  expect(new Date(toDateTimeField(date)).getTime()).toBe(new Date(2026, 1, 3, 4, 5).getTime());
});

test('a note is dated as the phone dates it: local digits, no offset', () => {
  const date = new Date(2026, 11, 25, 23, 59, 1, 2);
  expect(toLocalIso(date)).toBe('2026-12-25T23:59:01.002');
  expect(new Date(toLocalIso(date)).getTime()).toBe(date.getTime());
});

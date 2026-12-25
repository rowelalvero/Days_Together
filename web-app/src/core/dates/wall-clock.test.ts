import { afterEach, expect, test } from 'vitest';
import { localToday, wallClockFromDb, wallClockToDb } from './wall-clock';

const original = process.env.TZ;
afterEach(() => {
  if (original === undefined) delete process.env.TZ;
  else process.env.TZ = original;
});

test.each(['Asia/Manila', 'America/Los_Angeles', 'UTC'])('keeps the digits the phone wrote, in %s', (zone) => {
  process.env.TZ = zone;
  // PostgREST's rendering of a date the phone wrote as 2024-02-14T00:00:00.000.
  const stored = wallClockFromDb('2024-02-14T00:00:00+00:00');
  expect(stored).toEqual({ date: '2024-02-14', hour: 0, minute: 0 });
  expect(wallClockToDb(stored)).toBe('2024-02-14T00:00:00.000');
});

test('today follows the device, not UTC', () => {
  const now = new Date('2026-12-25T20:00:00Z');
  process.env.TZ = 'Asia/Manila';
  expect(localToday(now)).toBe('2026-12-26');
  process.env.TZ = 'America/Los_Angeles';
  expect(localToday(now)).toBe('2026-12-25');
});

test('refuses text that is not a timestamp', () => {
  expect(() => wallClockFromDb('soon')).toThrow(RangeError);
});

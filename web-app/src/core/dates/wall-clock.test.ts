import { afterEach, expect, test } from 'vitest';
import { addDays, firstOfMonth, formatWallDate, formatWallTime, fromTimeField, localToday, toTimeField, wallClockFromDb, wallClockToDb, weekday } from './wall-clock';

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

test.each(['Pacific/Kiritimati', 'America/Los_Angeles'])('day arithmetic and text ignore the time zone, in %s', (zone) => {
  process.env.TZ = zone;
  expect(addDays('2028-02-28', 1)).toBe('2028-02-29');
  expect(addDays('2026-12-31', 1)).toBe('2027-01-01');
  expect(firstOfMonth('2026-01-31', -1)).toBe('2025-12-01');
  expect(firstOfMonth('2026-01-31', 1)).toBe('2026-02-01');
  expect(weekday('2026-12-25')).toBe(5);
  expect(formatWallDate('2026-12-25')).toBe('December 25, 2026');
  expect(formatWallTime({ hour: 0, minute: 5 })).toMatch(/^12:05\sAM$/);
});

test('a time field reads back, and an empty one is no time', () => {
  expect(fromTimeField(toTimeField({ hour: 7, minute: 5 }))).toEqual({ hour: 7, minute: 5 });
  expect(fromTimeField('')).toBeNull();
});

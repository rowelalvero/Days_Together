import { expect, test } from 'vitest';
import { milestones, timeTogether, yearsOn } from './anniversary';

test('a leap day keeps its anniversary on the 28th, as on the phone', () => {
  expect(yearsOn('2024-02-29', '2024-02-29')).toBe(0);
  expect(yearsOn('2024-02-29', '2025-02-28')).toBe(1);
  expect(yearsOn('2024-02-29', '2025-03-01')).toBeNull();
  expect(yearsOn('2024-02-29', '2028-02-28')).toBeNull();
  expect(yearsOn('2024-02-29', '2028-02-29')).toBe(4);
  expect(yearsOn('2024-02-29', '2023-02-28')).toBeNull();
});

test.each([
  ['2024-05-12', '2024-05-12', [0, 0, 0, 0]],
  ['2024-05-12', '2026-12-25', [957, 2, 7, 13]],
  // The day before an anniversary, and the day itself.
  ['2024-05-12', '2026-05-11', [729, 1, 11, 29]],
  ['2024-05-12', '2026-05-12', [730, 2, 0, 0]],
  // From the end of a long month; never a negative number of days.
  ['2026-01-31', '2026-03-01', [29, 0, 1, 1]],
])('from %s to %s', (start, today, [totalDays, years, months, days]) => {
  expect(timeTogether(start, today)).toEqual({ totalDays, years, months, days });
});

test('milestones: what is behind and the next five, by date', () => {
  const { reached, next } = milestones('2024-05-12', '2025-05-12');
  expect(reached.map((m) => m.title)).toEqual(['1st anniversary', '200 days', '100 days', '30 days', 'First day']);
  expect(reached[0]!.date).toBe('2025-05-12');
  expect(next.map((m) => m.title)).toEqual(['500 days', '2nd anniversary', '1,000 days', '3rd anniversary', '4th anniversary']);
  expect(milestones('1990-01-01', '2026-01-02').next).toHaveLength(5);
  expect(milestones('2000-01-01', '2021-06-01').next[0]!.title).toBe('22nd anniversary');
});

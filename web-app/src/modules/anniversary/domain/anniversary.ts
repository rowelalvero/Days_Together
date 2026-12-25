import { addDays, addMonths, daysBetween, type WallClock } from '@/core/dates/wall-clock';

/** The start date is read as part of the workspace; milestones are computed from it. */
export interface AnniversaryRepository {
  setStart(coupleId: string, start: WallClock): Promise<void>;
}

// All dates here are `yyyy-MM-dd`.

/** How many years the couple reaches on this day; null when it's no anniversary. The first day is 0. */
export function yearsOn(start: string, day: string): number | null {
  const years = Number(day.slice(0, 4)) - Number(start.slice(0, 4));
  return years >= 0 && addMonths(start, years * 12) === day ? years : null;
}

/** The time since the start: in days, and as years, months and days. */
export function timeTogether(start: string, today: string) {
  let months = (Number(today.slice(0, 4)) - Number(start.slice(0, 4))) * 12 + Number(today.slice(5, 7)) - Number(start.slice(5, 7));
  if (addMonths(start, months) > today) months--;
  return {
    totalDays: daysBetween(start, today),
    years: Math.floor(months / 12),
    months: months % 12,
    days: daysBetween(addMonths(start, months), today),
  };
}

export interface Milestone {
  title: string;
  date: string;
}

/** The phone's day counts. It also counts 365 and 730 days, as anniversaries; here those fall on the real date. */
const dayCounts = [30, 100, 200, 500, 1000, 1500, 2000, 2500, 3000];
const rule = new Intl.PluralRules('en', { type: 'ordinal' });
const suffix: Partial<Record<Intl.LDMLPluralRule, string>> = { one: 'st', two: 'nd', few: 'rd' };

export function milestones(start: string, today: string): { reached: Milestone[]; next: Milestone[] } {
  const all = [{ title: 'First day', date: start }, ...dayCounts.map((n) => ({ title: `${n.toLocaleString('en')} days`, date: addDays(start, n) }))];
  for (let year = 1; year <= timeTogether(start, today).years + 5; year++) {
    all.push({ title: `${year}${suffix[rule.select(year)] ?? 'th'} anniversary`, date: addMonths(start, year * 12) });
  }
  all.sort((a, b) => (a.date < b.date ? -1 : 1));
  return { reached: all.filter((m) => m.date <= today).reverse(), next: all.filter((m) => m.date > today).slice(0, 5) };
}

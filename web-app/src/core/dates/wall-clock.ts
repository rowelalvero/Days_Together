/**
 * The database holds two kinds of date in the same column type:
 *
 * - Instants: memories, messages, `created_at`. True UTC; use `Date`.
 * - Wall clock: `couples.start_date` and calendar event dates. The phone writes
 *   the digits on its clock with no offset, so Postgres stores them as if they
 *   were UTC. Reading them as an instant shows the wrong day west of UTC.
 *
 * This type is for the second kind. It never meets a time zone.
 */
export interface WallClock {
  /** `yyyy-MM-dd` */
  readonly date: string;
  readonly hour: number;
  readonly minute: number;
}

const pad = (n: number, width = 2) => String(n).padStart(width, '0');

export function wallClockFromDb(value: string): WallClock {
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) throw new RangeError('Not a timestamp');
  return { date: d.toISOString().slice(0, 10), hour: d.getUTCHours(), minute: d.getUTCMinutes() };
}

/** The same text the phone's `toIso8601String()` writes: no offset. */
export function wallClockToDb({ date, hour, minute }: WallClock): string {
  return `${date}T${pad(hour)}:${pad(minute)}:00.000`;
}

/** Today on this device, `yyyy-MM-dd`, the key of moods and daily questions. */
export function localToday(now = new Date()): string {
  return `${pad(now.getFullYear(), 4)}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
}

// Arithmetic and text for `yyyy-MM-dd`, done in UTC so no time zone gets in.
const utc = (date: string) => new Date(`${date}T00:00:00Z`);
const longDate = new Intl.DateTimeFormat('en', { dateStyle: 'long', timeZone: 'UTC' });
const monthAndYear = new Intl.DateTimeFormat('en', { month: 'long', year: 'numeric', timeZone: 'UTC' });
const clock = new Intl.DateTimeFormat('en', { timeStyle: 'short', timeZone: 'UTC' });

export const formatWallDate = (date: string) => longDate.format(utc(date));
export const formatWallMonth = (date: string) => monthAndYear.format(utc(date));
export const formatWallTime = ({ hour, minute }: Pick<WallClock, 'hour' | 'minute'>) => clock.format(new Date(Date.UTC(2000, 0, 1, hour, minute)));

export function addDays(date: string, days: number): string {
  const d = utc(date);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

/** The first day of the month `months` away. */
export function firstOfMonth(date: string, months = 0): string {
  const d = utc(date);
  return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + months, 1)).toISOString().slice(0, 10);
}

/** 0 is Sunday. */
export const weekday = (date: string) => utc(date).getUTCDay();

export const toTimeField = ({ hour, minute }: Pick<WallClock, 'hour' | 'minute'>) => `${pad(hour)}:${pad(minute)}`;

/** Null when the field is empty. */
export function fromTimeField(value: string): { hour: number; minute: number } | null {
  const [, hour, minute] = /^(\d\d):(\d\d)/.exec(value) ?? [];
  return hour ? { hour: Number(hour), minute: Number(minute) } : null;
}

/** The same day `months` on, or that month's last day when it is shorter: February 29 becomes the 28th. */
export function addMonths(date: string, months: number): string {
  const sameDay = firstOfMonth(date, months).slice(0, 8) + date.slice(8);
  const last = addDays(firstOfMonth(date, months + 1), -1);
  return sameDay < last ? sameDay : last;
}

export const daysBetween = (from: string, to: string) => Math.round((utc(to).getTime() - utc(from).getTime()) / 86_400_000);

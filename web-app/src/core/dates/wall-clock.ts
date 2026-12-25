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

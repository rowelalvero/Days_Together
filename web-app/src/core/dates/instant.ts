// For true instants, shown on this device's clock. Wall-clock dates have their
// own file.
const pad = (n: number, width = 2) => String(n).padStart(width, '0');
const day = new Intl.DateTimeFormat('en', { month: 'short', day: 'numeric' });
const month = new Intl.DateTimeFormat('en', { month: 'long', year: 'numeric' });
const full = new Intl.DateTimeFormat('en', { dateStyle: 'long', timeStyle: 'short' });

const time = new Intl.DateTimeFormat('en', { timeStyle: 'short' });

export const formatDay = (date: Date) => day.format(date);
export const formatMonth = (date: Date) => month.format(date);
export const formatDateTime = (date: Date) => full.format(date);
export const formatTime = (date: Date) => time.format(date);

/** `yyyy-MM-ddTHH:mm` on this device's clock: the value of a datetime-local field. `new Date()` reads it back. */
export function toDateTimeField(d: Date): string {
  return `${pad(d.getFullYear(), 4)}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

/** What Dart's `DateTime.now().toIso8601String()` writes: this device's clock, with no offset. */
export function toLocalIso(d: Date): string {
  return `${toDateTimeField(d)}:${pad(d.getSeconds())}.${pad(d.getMilliseconds(), 3)}`;
}

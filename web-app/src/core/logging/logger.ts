/** What a log line may carry. No ids, emails, tokens or anything a partner wrote. */
export interface LogFields {
  kind?: string;
  code?: string;
  digest?: string;
  durationMs?: number;
}

const allowed = ['kind', 'code', 'digest', 'durationMs'] as const satisfies readonly (keyof LogFields)[];

/** One JSON line per event. `event` is a fixed name such as `memory.save_failed`. */
export function log(level: 'info' | 'warn' | 'error', event: string, fields: LogFields = {}): void {
  // Copied field by field: a wider object passed by mistake stays out of the log.
  const safe = Object.fromEntries(allowed.flatMap((key) => (fields[key] === undefined ? [] : [[key, fields[key]]])));
  console[level](JSON.stringify({ time: new Date().toISOString(), level, event, ...safe }));
}

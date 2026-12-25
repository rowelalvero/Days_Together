// Values the web copies from the phone and the server. These fail when one
// side changes alone.
import { readFileSync } from 'node:fs';
import { expect, test } from 'vitest';
import { calendarEventTypes } from '@/modules/activities';
import { partnerNotices } from './notifications/partner-notifier';

const repoFile = (path: string) => readFileSync(new URL(`../../../${path}`, import.meta.url), 'utf8');

test('notice names match the push function', () => {
  const source = repoFile('supabase/functions/send-push-notification/notices.ts');
  const catalogue = /export const NOTICES[^{]*\{([\s\S]*?)\n\};/.exec(source)?.[1] ?? '';
  const names = [...catalogue.matchAll(/^ {2}(\w+):/gm)].map((m) => m[1]);
  expect(names.length).toBeGreaterThan(20);
  expect([...partnerNotices].sort()).toEqual(names.sort());
});

test('calendar event types match the phone, in order', () => {
  const source = repoFile('lib/features/calendar/domain/entities/calendar_event_model.dart');
  const values = /enum CalendarEventType \{([^}]*)\}/.exec(source)?.[1]?.split(',').map((v) => v.trim());
  expect(calendarEventTypes).toEqual(values);
});

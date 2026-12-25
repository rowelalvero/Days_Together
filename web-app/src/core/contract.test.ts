// Values the web copies from the phone and the server. These fail when one
// side changes alone.
import { readFileSync, readdirSync } from 'node:fs';
import { expect, test } from 'vitest';
import { calendarEventTypes } from '@/modules/activities';
import { dailyQuestions } from '@/modules/dashboard';
import { memoryMoods } from '@/modules/memories';
import { notificationFeatures } from '@/modules/settings';
import { coupleTables } from './realtime/live-feed';
import { presenceTopic } from './realtime/supabase-live-feed';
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

test('memory moods match the phone, in order', () => {
  const source = repoFile('lib/features/timeline/presentation/widgets/edit_item_mood_selector.dart');
  const moods = /moods = \[([^\]]*)\]/.exec(source)?.[1]?.split(',').map((v) => v.trim().slice(1, -1));
  expect(memoryMoods).toEqual(moods);
});

test('daily questions match the phone, in order', () => {
  const source = repoFile('lib/features/mood/daily_mood_controller.dart');
  const list = /_defaultQuestions = \[([\s\S]*?)\n {2}\];/.exec(source)?.[1] ?? '';
  const questions = [...list.matchAll(/^ {4}(['"])(.*)\1,$/gm)].map((m) => m[2]);
  expect(questions.length).toBeGreaterThan(5);
  expect(dailyQuestions).toEqual(questions);
});

test("notification switches match the phone's, in order", () => {
  const source = repoFile('lib/features/settings/presentation/widgets/feature_notifications_card.dart');
  expect([...source.matchAll(/key: '(\w+)_enabled'/g)].map((m) => m[1])).toEqual(notificationFeatures);
});

test('presence uses the channel the phone joins and the server admits', () => {
  expect(repoFile('lib/core/session/partner_presence.dart')).toContain("'couple_presence_$coupleId'");
  expect(repoFile('supabase/migrations/20261003030000_private_couple_presence.sql')).toContain("'couple_presence_' || c.id::text");
  expect(presenceTopic('X')).toBe('couple_presence_X');
});

test('the server publishes every table the pages follow', () => {
  const folder = new URL('../../../supabase/migrations/', import.meta.url);
  const migrations = readdirSync(folder).map((name) => readFileSync(new URL(name, folder), 'utf8')).join('\n').replaceAll('"', '');
  for (const table of [...coupleTables, 'couples']) {
    expect(migrations).toMatch(new RegExp(`alter publication supabase_realtime add table (only )?public\\.${table};`, 'i'));
  }
});

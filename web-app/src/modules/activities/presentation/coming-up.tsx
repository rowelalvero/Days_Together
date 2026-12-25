'use client';

import Link from 'next/link';
import { addDays, daysBetween, formatWallDate, localToday } from '@/core/dates/wall-clock';
import { QueryStatus } from '@/shared/components/query-status';
import { useToday } from '@/shared/hooks/use-today';
import { isOn } from '../domain/activity';
import { useBucketList, useCalendarEvents } from './use-activities';

const horizon = 30;
const away = (days: number) => (days === 0 ? 'Today' : days === 1 ? 'Tomorrow' : `in ${days} days`);

/** The next few events and dated goals. */
export function ComingUp({ coupleId }: { coupleId: string }) {
  const today = useToday();
  // Asked before the day is known only while the page is still coming alive.
  const from = today ?? localToday();
  const events = useCalendarEvents(coupleId, { from, to: addDays(from, horizon) });
  const goals = useBucketList(coupleId);
  if (!today || !events.data || !goals.data) {
    return <QueryStatus what="what’s coming up" error={events.error ?? goals.error} retry={() => void Promise.all([events.refetch(), goals.refetch()])} />;
  }
  const next = Array.from({ length: horizon + 1 }, (_, i) => addDays(today, i))
    .flatMap((day) => [
      ...events.data.filter((e) => isOn(e, day)).map((e) => ({ id: e.id, day, title: e.title, href: '/activities/calendar' })),
      ...goals.data.filter((g) => !g.isCompleted && g.scheduledAt?.date === day).map((g) => ({ id: g.id, day, title: g.title, href: '/activities' })),
    ])
    .slice(0, 4);
  if (next.length === 0) {
    return (
      <p className="text-muted-foreground">
        Nothing in the next month.{' '}
        <Link href="/activities/calendar" className="text-primary-text underline underline-offset-4">
          Plan something
        </Link>
      </p>
    );
  }
  return (
    <ul>
      {next.map(({ id, day, title, href }) => (
        <li key={id} className="relative flex items-baseline justify-between gap-4 border-b py-3 transition-colors hover:bg-accent">
          <div className="min-w-0">
            <Link href={href} className="font-serif text-title font-medium wrap-anywhere after:absolute after:inset-0">
              {title}
            </Link>
            <p className="text-caption text-muted-foreground">{formatWallDate(day)}</p>
          </div>
          <p className="shrink-0 font-mono text-caption">{away(daysBetween(today, day))}</p>
        </li>
      ))}
    </ul>
  );
}

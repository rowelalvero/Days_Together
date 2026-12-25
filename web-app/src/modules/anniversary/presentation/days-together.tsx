'use client';

import Link from 'next/link';
import { daysBetween, type WallClock } from '@/core/dates/wall-clock';
import { useToday } from '@/shared/hooks/use-today';
import { milestones, timeTogether } from '../domain/anniversary';

/** The count and what it is heading for; the whole of it leads to the anniversary page. */
export function DaysTogether({ start }: { start: WallClock | null }) {
  const today = useToday();
  const link = 'after:absolute after:inset-0';
  if (!start) {
    return (
      <p className="relative font-serif text-heading">
        <Link href="/anniversary" className={`${link} text-primary-text underline underline-offset-4`}>
          Set the day your story began
        </Link>
      </p>
    );
  }
  const total = today && timeTogether(start.date, today).totalDays;
  const { reached, next } = today ? milestones(start.date, today) : { reached: [], next: [] };
  const [last, coming] = [reached[0], next[0]];
  return (
    <div className="relative">
      <p className="font-serif">
        <Link href="/anniversary" className={link}>
          {/* Holds its place until the browser knows the day. */}
          <span className="block min-h-[1em] text-[clamp(4rem,14vw,8rem)] leading-none font-medium text-primary-text">{total?.toLocaleString('en')}</span>
          <span className="mt-3 block text-heading">{total === 1 ? 'day' : 'days'} together</span>
        </Link>
      </p>
      <p className="mt-1 min-h-[1lh] text-muted-foreground">
        {today && (last?.date === today ? `${last.title} today` : coming && `${coming.title} in ${daysBetween(today, coming.date)} days`)}
      </p>
    </div>
  );
}

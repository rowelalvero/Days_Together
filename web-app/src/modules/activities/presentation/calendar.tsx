'use client';

import { ChevronLeft, ChevronRight, Pencil, Trash2 } from 'lucide-react';
import Link from 'next/link';
import { useState, type ReactNode } from 'react';
import { isPartners } from '@/core/authorship';
import { addDays, firstOfMonth, formatWallDate, formatWallMonth, formatWallTime, localToday, weekday } from '@/core/dates/wall-clock';
import { useContainer } from '@/core/di/container-provider';
import { errorMessage } from '@/core/errors/error-message';
import { yearsOn } from '@/modules/anniversary';
import { AskToDelete } from '@/modules/deletion-requests';
import { useMemoriesBetween } from '@/modules/memories';
import type { Member } from '@/modules/workspace';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { FormDialog } from '@/shared/components/form-dialog';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { useToday } from '@/shared/hooks/use-today';
import { cn } from '@/shared/lib/cn';
import { isOn, type CalendarEvent } from '../domain/activity';
import { EventForm, eventTypeNames } from './event-form';
import { useBucketList, useCalendarEvents, useRefreshCalendar } from './use-activities';

interface Props {
  coupleId: string;
  startDate: string | null;
  me: Member;
  partner: Member | null;
}

export function Calendar(props: Props) {
  const today = useToday();
  return today ? <Month {...props} today={today} /> : <QueryStatus what="your calendar" error={null} retry={() => {}} />;
}

function Month({ coupleId, startDate, me, partner, today }: Props & { today: string }) {
  const [selected, setSelected] = useState(today);
  const month = firstOfMonth(selected);
  const next = firstOfMonth(selected, 1);
  const events = useCalendarEvents(coupleId, { from: month, to: addDays(next, -1) });
  // Memories are instants: this month on this device's clock.
  const memories = useMemoriesBetween(coupleId, month, next);
  const bucketList = useBucketList(coupleId);
  const failed = [events, memories, bucketList].filter((q) => q.error);

  const on = (day: string) => ({
    events: events.data?.filter((e) => isOn(e, day)) ?? [],
    memories: memories.data?.filter((m) => localToday(m.date) === day) ?? [],
    goals: bucketList.data?.filter((i) => i.scheduledAt?.date === day) ?? [],
    years: startDate ? yearsOn(startDate, day) : null,
  });
  const count = (day: string) => {
    const d = on(day);
    return d.events.length + d.memories.length + d.goals.length + (d.years === null ? 0 : 1);
  };

  const days: string[] = [];
  for (let day = month; day < next; day = addDays(day, 1)) days.push(day);

  return (
    <div className="grid gap-10 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
      <section aria-label="Month">
        <div className="flex items-center justify-between pb-4">
          <h2 aria-live="polite" className="font-serif text-heading font-medium">
            {formatWallMonth(month)}
          </h2>
          <div className="flex">
            {selected !== today && (
              <Button variant="ghost" onClick={() => setSelected(today)}>
                Today
              </Button>
            )}
            <Button variant="ghost" size="icon" aria-label="Previous month" onClick={() => setSelected(firstOfMonth(selected, -1))}>
              <ChevronLeft aria-hidden />
            </Button>
            <Button variant="ghost" size="icon" aria-label="Next month" onClick={() => setSelected(next)}>
              <ChevronRight aria-hidden />
            </Button>
          </div>
        </div>
        <div className="grid grid-cols-7 gap-y-1 text-center">
          {['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].map((d) => (
            <span key={d} aria-hidden className="pb-2 text-caption text-muted-foreground">
              {d}
            </span>
          ))}
          {days.map((day, i) => {
            const n = count(day);
            return (
              <button
                key={day}
                type="button"
                style={i === 0 ? { gridColumnStart: weekday(day) + 1 } : undefined}
                aria-label={formatWallDate(day) + (n ? `, ${n} item${n === 1 ? '' : 's'}` : '')}
                aria-pressed={day === selected}
                aria-current={day === today ? 'date' : undefined}
                onClick={() => setSelected(day)}
                className={cn(
                  'relative mx-auto grid size-11 cursor-pointer place-items-center rounded-full font-mono text-caption transition-colors hover:bg-accent',
                  day === today && 'font-bold text-primary-text',
                  day === selected && 'bg-primary text-primary-foreground hover:bg-primary',
                )}
              >
                {Number(day.slice(8))}
                {n > 0 && <span aria-hidden className={cn('absolute bottom-1.5 size-1 rounded-full bg-primary', day === selected && 'bg-primary-foreground')} />}
              </button>
            );
          })}
        </div>
      </section>
      <section aria-labelledby="day">
        <div className="flex flex-wrap items-center justify-between gap-2 pb-4">
          <h2 id="day" className="font-serif text-heading font-medium">
            {formatWallDate(selected)}
          </h2>
          <AddEvent coupleId={coupleId} day={selected} />
        </div>
        {failed.length > 0 && (
          <div role="alert" className="mb-4 grid justify-items-start gap-2">
            <p>Some of this month didn’t load. {errorMessage(failed[0]!.error)}</p>
            <Button variant="outline" onClick={() => failed.forEach((q) => void q.refetch())}>
              Try again
            </Button>
          </div>
        )}
        <DayItems day={on(selected)} empty={count(selected) === 0} loading={!events.data} me={me} partner={partner} />
      </section>
    </div>
  );
}

function DayItems({ day, empty, loading, me, partner }: {
  day: { events: CalendarEvent[]; memories: { id: string; title: string; mood: string }[]; goals: { id: string; title: string }[]; years: number | null };
  empty: boolean;
  loading: boolean;
  me: Member;
  partner: Member | null;
}) {
  if (empty) return <p className="border-t pt-4 text-muted-foreground">{loading ? 'Loading…' : 'Nothing on this day yet.'}</p>;
  return (
    <ul className="border-t">
      {day.years !== null && (
        <Row title={day.years === 0 ? 'The day we met' : `${day.years} year${day.years === 1 ? '' : 's'} together`} href="/anniversary" note="Anniversary" />
      )}
      {day.events.map((event) => (
        <Row
          key={event.id}
          title={event.title}
          note={[event.time && formatWallTime(event.time), eventTypeNames[event.type]].filter(Boolean).join(' · ')}
          details={event.description}
          actions={<EventActions event={event} me={me} partner={partner} />}
        />
      ))}
      {day.memories.map((m) => (
        <Row key={m.id} title={m.title} href={`/memories/${m.id}`} note={`${m.mood} Memory`} />
      ))}
      {day.goals.map((g) => (
        <Row key={g.id} title={g.title} href="/activities" note="Bucket list" />
      ))}
    </ul>
  );
}

function Row({ title, note, details, href, actions }: { title: string; note: string; details?: string | null; href?: string; actions?: ReactNode }) {
  return (
    <li className="relative flex items-start justify-between gap-3 border-b py-3">
      <div className="min-w-0">
        <p className="font-serif text-title font-medium wrap-anywhere">
          {href ? (
            <Link href={href} className="after:absolute after:inset-0">
              {title}
            </Link>
          ) : (
            title
          )}
        </p>
        <p className="text-caption text-muted-foreground">{note}</p>
        {details && <p className="mt-1 whitespace-pre-line wrap-anywhere">{details}</p>}
      </div>
      {actions}
    </li>
  );
}

function AddEvent({ coupleId, day }: { coupleId: string; day: string }) {
  const { calendarActions } = useContainer();
  const refresh = useRefreshCalendar();
  // One id until it's saved, so trying again can't add it twice.
  const [id, setId] = useState(() => crypto.randomUUID());
  return (
    <FormDialog trigger={<Button variant="outline">Add event</Button>} title="New event" description="It appears on both your calendars.">
      {(close) => (
        <EventForm
          day={day}
          action="Add event"
          onSave={async (content) => {
            await calendarActions.add(coupleId, { id, ...content });
            setId(crypto.randomUUID());
            void refresh();
            close();
          }}
        />
      )}
    </FormDialog>
  );
}

function EventActions({ event, me, partner }: { event: CalendarEvent; me: Member; partner: Member | null }) {
  const { calendarActions } = useContainer();
  const refresh = useRefreshCalendar();
  const theirs = isPartners(event.createdBy, me.id);
  const removeButton = (
    <Button variant="ghost" size="icon" aria-label={`${theirs ? 'Ask to delete' : 'Delete'} ${event.title}`}>
      <Trash2 aria-hidden />
    </Button>
  );
  if (theirs) {
    return <AskToDelete trigger={removeButton} table="calendar_events" id={event.id} noun="event" authorName={partner?.name || 'your partner'} />;
  }
  return (
    <div className="flex">
      <FormDialog
        trigger={
          <Button variant="ghost" size="icon" aria-label={`Edit ${event.title}`}>
            <Pencil aria-hidden />
          </Button>
        }
        title="Edit event"
        description="Changes appear on both your calendars."
      >
        {(close) => (
          <EventForm
            event={event}
            day={event.date}
            action="Save changes"
            onSave={async (content) => {
              await calendarActions.update({ id: event.id, ...content });
              void refresh();
              close();
            }}
          />
        )}
      </FormDialog>
      <ConfirmDialog
        trigger={removeButton}
        title="Delete this event?"
        description={`“${event.title}” goes from both your calendars. This can’t be undone.`}
        action={{ idle: 'Delete event', pending: 'Deleting…' }}
        onConfirm={async () => {
          await calendarActions.delete(event.id);
          await refresh();
        }}
      />
    </div>
  );
}

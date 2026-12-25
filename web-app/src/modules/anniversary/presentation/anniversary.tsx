'use client';

import { useRouter } from 'next/navigation';
import { useForm } from 'react-hook-form';
import { daysBetween, formatWallDate, formatWallTime, fromTimeField, localToday, toTimeField, type WallClock } from '@/core/dates/wall-clock';
import { useContainer } from '@/core/di/container-provider';
import { errorMessage } from '@/core/errors/error-message';
import { EmptyState } from '@/shared/components/empty-state';
import { FormDialog, FormDialogActions } from '@/shared/components/form-dialog';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { TextField } from '@/shared/components/ui/field';
import { useToday } from '@/shared/hooks/use-today';
import { milestones, timeTogether, type Milestone } from '../domain/anniversary';

const plural = (n: number, noun: string) => `${n.toLocaleString('en')} ${noun}${n === 1 ? '' : 's'}`;

export function Anniversary({ coupleId, start }: { coupleId: string; start: WallClock | null }) {
  const today = useToday();
  if (!start) {
    return (
      <EmptyState title="When did your story begin?" action={<StartDialog coupleId={coupleId} start={null} />}>
        Set the day you count from, and the days, anniversaries and milestones follow. Your phones use the same date.
      </EmptyState>
    );
  }
  if (!today) return <QueryStatus what="your days together" error={null} retry={() => {}} />;

  const { totalDays, years, months, days } = timeTogether(start.date, today);
  const { reached, next } = milestones(start.date, today);
  const parts = [years && plural(years, 'year'), months && plural(months, 'month'), plural(days, 'day')].filter(Boolean);
  return (
    <div className="grid gap-12">
      <div className="flex flex-wrap items-end justify-between gap-6 border-b pb-8">
        <div>
          <p>
            <span className="block font-serif text-[clamp(4rem,14vw,8rem)] leading-none font-medium text-primary-text">{totalDays.toLocaleString('en')}</span>
            <span className="mt-3 block font-serif text-heading">{totalDays === 1 ? 'day' : 'days'} together</span>
          </p>
          <p className="mt-2 text-muted-foreground">
            {totalDays > 30 && `${parts.join(', ')}. `}Since {formatWallDate(start.date)}
            {(start.hour > 0 || start.minute > 0) && ` at ${formatWallTime(start)}`}.
          </p>
        </div>
        <StartDialog coupleId={coupleId} start={start} />
      </div>
      <div className="grid gap-12 md:grid-cols-2">
        <Milestones title="Coming up" items={next} today={today} />
        <Milestones title="Behind you" items={reached} today={today} />
      </div>
    </div>
  );
}

function Milestones({ title, items, today }: { title: string; items: Milestone[]; today: string }) {
  return (
    <section aria-label={title}>
      <h2 className="border-b pb-2 font-medium text-muted-foreground">{title}</h2>
      <ul>
        {items.map((m) => {
          const away = daysBetween(today, m.date);
          return (
            <li key={m.title} className="flex items-baseline justify-between gap-4 border-b py-3">
              <div>
                <p className="font-serif text-title font-medium">{m.title}</p>
                <p className="text-caption text-muted-foreground">{formatWallDate(m.date)}</p>
              </div>
              {away >= 0 && <p className="shrink-0 font-mono text-caption">{away === 0 ? 'Today' : `in ${plural(away, 'day')}`}</p>}
            </li>
          );
        })}
      </ul>
    </section>
  );
}

function StartDialog({ coupleId, start }: { coupleId: string; start: WallClock | null }) {
  return (
    <FormDialog
      trigger={<Button variant={start ? 'outline' : 'primary'}>{start ? 'Change date' : 'Set the date'}</Button>}
      title={start ? 'Change your start date' : 'Set your start date'}
      description="It changes for both of you, here and on your phones."
    >
      {(close) => <StartForm coupleId={coupleId} start={start} onSaved={close} />}
    </FormDialog>
  );
}

function StartForm({ coupleId, start, onSaved }: { coupleId: string; start: WallClock | null; onSaved: () => void }) {
  const { anniversary } = useContainer();
  const router = useRouter();
  const { register, handleSubmit, setError, formState } = useForm({
    defaultValues: { date: start?.date ?? '', time: start && (start.hour || start.minute) ? toTimeField(start) : '' },
  });
  const { errors, isSubmitting } = formState;
  const submit = handleSubmit(async ({ date, time }) => {
    try {
      await anniversary.setStart(coupleId, { date, ...(fromTimeField(time) ?? { hour: 0, minute: 0 }) });
      // The date comes with the workspace, which the server reads.
      router.refresh();
      onSaved();
    } catch (error) {
      setError('root', { message: errorMessage(error) });
    }
  });
  return (
    <form method="post" noValidate onSubmit={submit} className="grid gap-6">
      <div className="grid gap-6 sm:grid-cols-2">
        <TextField
          label="Date"
          type="date"
          error={errors.date?.message}
          {...register('date', { validate: (v) => (v >= '1900-01-01' && v <= localToday()) || 'Choose a day up to today' })}
        />
        <TextField label="Time (optional)" type="time" {...register('time')} />
      </div>
      <FormDialogActions failure={errors.root?.message} pending={isSubmitting} action="Save date" />
    </form>
  );
}

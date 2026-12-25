'use client';

import { useForm } from 'react-hook-form';
import { fromTimeField, toTimeField } from '@/core/dates/wall-clock';
import { errorMessage } from '@/core/errors/error-message';
import { FormDialogActions } from '@/shared/components/form-dialog';
import { TextAreaField, TextField } from '@/shared/components/ui/field';
import { calendarEventTypes, type CalendarEvent, type CalendarEventContent, type CalendarEventType } from '../domain/activity';

export const eventTypeNames: Record<CalendarEventType, string> = {
  anniversary: 'Anniversary',
  birthday: 'Birthday',
  date: 'Date',
  travel: 'Travel',
  other: 'Other',
};

interface Fields {
  title: string;
  description: string;
  date: string;
  time: string;
  type: CalendarEventType;
}

export function EventForm({ event, day, action, onSave }: {
  event?: CalendarEvent;
  day: string;
  action: string;
  onSave: (content: Omit<CalendarEventContent, 'id'>) => Promise<void>;
}) {
  const { register, handleSubmit, setError, formState } = useForm<Fields>({
    defaultValues: {
      title: event?.title ?? '',
      description: event?.description ?? '',
      date: event?.date ?? day,
      time: event?.time ? toTimeField(event.time) : '',
      type: event?.type ?? 'date',
    },
  });
  const { errors, isSubmitting } = formState;

  const submit = handleSubmit(async ({ title, description, date, time, type }) => {
    try {
      await onSave({
        title: title.trim(),
        description: description.trim() || null,
        date,
        time: fromTimeField(time),
        type,
        isRecurringYearly: event?.isRecurringYearly ?? false,
      });
    } catch (error) {
      setError('root', { message: errorMessage(error) });
    }
  });

  return (
    <form method="post" noValidate onSubmit={submit} className="grid gap-6">
      <TextField
        label="Title"
        error={errors.title?.message}
        {...register('title', { validate: (v) => !!v.trim() || 'Give this event a title' })}
      />
      <div className="grid gap-6 sm:grid-cols-2">
        <TextField
          label="Date"
          type="date"
          error={errors.date?.message}
          // The phone's range.
          {...register('date', { validate: (v) => (v >= '2000-01-01' && v <= '2100-01-01') || 'Choose a date between 2000 and 2100' })}
        />
        <TextField label="Time (optional)" type="time" {...register('time')} />
      </div>
      <fieldset>
        <legend className="mb-1.5 font-medium">Type</legend>
        <div className="flex flex-wrap gap-2">
          {calendarEventTypes.map((type) => (
            <label
              key={type}
              className="flex h-11 cursor-pointer items-center rounded-sm border border-input px-3 transition-colors hover:bg-accent has-checked:border-primary has-checked:bg-accent has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-primary md:h-10"
            >
              <input type="radio" value={type} className="sr-only" {...register('type')} />
              {eventTypeNames[type]}
            </label>
          ))}
        </div>
      </fieldset>
      <TextAreaField label="Details (optional)" {...register('description')} />
      <FormDialogActions failure={errors.root?.message} pending={isSubmitting} action={action} />
    </form>
  );
}

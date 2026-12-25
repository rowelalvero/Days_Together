'use client';

import { useForm, useWatch } from 'react-hook-form';
import { fromTimeField, localToday, toTimeField, type WallClock } from '@/core/dates/wall-clock';
import { errorMessage } from '@/core/errors/error-message';
import { FormDialogActions } from '@/shared/components/form-dialog';
import { TextField } from '@/shared/components/ui/field';
import type { BucketItem } from '../domain/activity';

interface Fields {
  title: string;
  date: string;
  time: string;
}

export function BucketItemForm({ item, titleLocked = false, action, onSave }: {
  item?: BucketItem;
  /** The partner's: its date is shared, its title isn't. */
  titleLocked?: boolean;
  action: string;
  onSave: (content: { title: string; scheduledAt: WallClock | null }) => Promise<void>;
}) {
  const at = item?.scheduledAt;
  const { register, handleSubmit, setError, control, formState } = useForm<Fields>({
    defaultValues: { title: item?.title ?? '', date: at?.date ?? '', time: at && (at.hour || at.minute) ? toTimeField(at) : '' },
  });
  const { errors, isSubmitting } = formState;
  const date = useWatch({ control, name: 'date' });

  const submit = handleSubmit(async ({ title, date, time }) => {
    try {
      await onSave({ title: title.trim(), scheduledAt: date ? { date, ...(fromTimeField(time) ?? { hour: 0, minute: 0 }) } : null });
    } catch (error) {
      setError('root', { message: errorMessage(error) });
    }
  });

  return (
    <form method="post" noValidate onSubmit={submit} className="grid gap-6">
      <TextField
        label="What do you want to do?"
        readOnly={titleLocked}
        hint={titleLocked ? 'Only the person who added this can reword it.' : undefined}
        error={errors.title?.message}
        {...register('title', { validate: (v) => !!v.trim() || 'Describe your adventure' })}
      />
      <div className="grid gap-6 sm:grid-cols-2">
        <TextField
          label="Date (optional)"
          type="date"
          error={errors.date?.message}
          {...register('date', { validate: (v) => !v || v === at?.date || v >= localToday() || 'Choose today or later' })}
        />
        <TextField label="Time (optional)" type="time" disabled={!date} {...register('time')} />
      </div>
      <FormDialogActions failure={errors.root?.message} pending={isSubmitting} action={action} />
    </form>
  );
}

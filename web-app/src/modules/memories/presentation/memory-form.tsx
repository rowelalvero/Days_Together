'use client';

import Link from 'next/link';
import { useState, type ReactNode } from 'react';
import { useForm } from 'react-hook-form';
import { toDateTimeField } from '@/core/dates/instant';
import { errorMessage } from '@/core/errors/error-message';
import { PhotoPicker, usePhotoDrafts } from '@/modules/photos';
import { Button } from '@/shared/components/ui/button';
import { TextAreaField, TextField } from '@/shared/components/ui/field';
import { memoryMoods, type Memory, type MemoryContent } from '../domain/memory';

interface Fields {
  title: string;
  description: string;
  location: string;
  when: string;
  mood: string;
}

const moodNames: Record<(typeof memoryMoods)[number], string> = {
  '😍': 'In love',
  '🥳': 'Celebrating',
  '😂': 'Laughing',
  '😢': 'Tearful',
  '🏠': 'At home',
};

/** The phone's range: 2000 to a year from now. */
function checkWhen(value: string): true | string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return 'Choose a date and time';
  if (date.getFullYear() < 2000) return 'Choose a date from 2000 on';
  return date.getTime() <= Date.now() + 365 * 86_400_000 || 'Choose a date within the next year';
}

export function MemoryForm({ id, memory, cancelHref, action, notice, onSave }: {
  id: string;
  memory?: Memory;
  cancelHref: string;
  action: string;
  notice?: ReactNode;
  /** Resolves once saved and on its way elsewhere; a rejection keeps the form as typed. */
  onSave: (content: MemoryContent) => Promise<void>;
}) {
  const [defaults] = useState<Fields>(() => ({
    title: memory?.title ?? '',
    description: memory?.description ?? '',
    location: memory?.location ?? '',
    when: toDateTimeField(memory?.date ?? new Date()),
    mood: memory?.mood ?? memoryMoods[0],
  }));
  const { register, handleSubmit, setError, formState } = useForm<Fields>({ defaultValues: defaults });
  const photos = usePhotoDrafts(id, memory?.photoRefs ?? []);
  const { errors, isSubmitting, isSubmitSuccessful } = formState;
  const pending = isSubmitting || isSubmitSuccessful;

  const submit = handleSubmit(async ({ title, description, location, when, mood }) => {
    try {
      await onSave({
        title: title.trim(),
        description: description.trim(),
        location: location.trim() || null,
        // The field has no seconds, so an untouched one keeps the date it had.
        date: memory && when === defaults.when ? memory.date : new Date(when),
        mood,
        photoRefs: await photos.upload(),
      });
    } catch (error) {
      setError('root', { message: errorMessage(error) });
    }
  });

  return (
    <form method="post" noValidate onSubmit={submit} className="grid max-w-prose gap-6">
      <TextField
        label="Title"
        autoFocus={!memory}
        error={errors.title?.message}
        {...register('title', { validate: (v) => !!v.trim() || 'Give this memory a title' })}
      />
      <TextAreaField label="What happened" className="min-h-40" {...register('description')} />
      <div className="grid gap-6 sm:grid-cols-2">
        <TextField label="When" type="datetime-local" error={errors.when?.message} {...register('when', { validate: checkWhen })} />
        <TextField label="Where" autoComplete="off" {...register('location')} />
      </div>
      <fieldset>
        <legend className="mb-1.5 font-medium">Mood</legend>
        <div className="flex flex-wrap gap-2">
          {memoryMoods.map((mood) => (
            <label
              key={mood}
              className="flex h-11 cursor-pointer items-center gap-2 rounded-sm border border-input px-3 transition-colors hover:bg-accent has-checked:border-primary has-checked:bg-accent has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-primary md:h-10"
            >
              <input type="radio" value={mood} className="sr-only" {...register('mood')} />
              <span aria-hidden>{mood}</span>
              {moodNames[mood]}
            </label>
          ))}
        </div>
      </fieldset>
      <PhotoPicker {...photos} />
      {notice}
      {errors.root && (
        <p role="alert" className="text-destructive-text">
          {errors.root.message}
        </p>
      )}
      <div className="flex flex-wrap gap-2">
        <Button type="submit" disabled={pending}>
          {pending ? 'Saving…' : action}
        </Button>
        <Button asChild variant="ghost">
          <Link href={cancelHref}>Cancel</Link>
        </Button>
      </div>
    </form>
  );
}

'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState, type ChangeEvent } from 'react';
import { useForm } from 'react-hook-form';
import { toast } from 'sonner';
import { useContainer } from '@/core/di/container-provider';
import { AppError } from '@/core/errors/app-error';
import { errorMessage } from '@/core/errors/error-message';
import { Avatar, prepareImage, usePhotoKey } from '@/modules/photos';
import type { Member } from '@/modules/workspace';
import { Button } from '@/shared/components/ui/button';
import { TextField } from '@/shared/components/ui/field';

export function ProfileForm({ me }: { me: Member }) {
  const { settings } = useContainer();
  const router = useRouter();
  const { register, handleSubmit, setError, formState } = useForm<{ name: string }>();
  const { errors, isSubmitting } = formState;
  const submit = handleSubmit(async (values) => {
    const name = values.name.trim();
    try {
      await settings.updateProfile(me.id, { name });
      toast.success('Name saved');
      router.refresh();
    } catch (error) {
      setError('name', { message: errorMessage(error) });
    }
  });
  return (
    <div className="grid w-full max-w-prose gap-6">
      <PhotoButton me={me} />
      <form method="post" noValidate onSubmit={submit} className="flex flex-wrap items-start gap-2">
        <div className="min-w-0 grow">
          <TextField
            label="Your name"
            // On the field, not in useForm: that would replace what was typed while the page loaded.
            defaultValue={me.name ?? ''}
            autoComplete="given-name"
            hint="Your partner sees this too."
            error={errors.name?.message}
            {...register('name', { validate: (v) => !!v.trim() || 'Enter a name' })}
          />
        </div>
        {/* Level with the field, below its label. */}
        <Button type="submit" variant="outline" disabled={isSubmitting} className="mt-[calc(1lh+0.375rem)]">
          {isSubmitting ? 'Saving…' : 'Save name'}
        </Button>
      </form>
    </div>
  );
}

function PhotoButton({ me }: { me: Member }) {
  const { profileActions } = useContainer();
  const { owner, key } = usePhotoKey();
  const router = useRouter();
  const [saving, setSaving] = useState(false);
  const pick = async (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file || !key) return;
    setSaving(true);
    try {
      await profileActions.setPhoto(owner, key, await prepareImage(file, 512));
      toast.success('Photo saved');
      router.refresh();
    } catch (error) {
      const unreadable = error instanceof AppError && error.code === 'NOT_AN_IMAGE';
      toast.error(unreadable ? 'This browser can’t read that file. Choose a JPEG, PNG or WebP picture.' : errorMessage(error));
    }
    setSaving(false);
  };
  return (
    <div className="flex items-center gap-4">
      <Avatar name={me.name} avatarRef={me.avatarRef} className="size-16" />
      {key === null ? (
        <p className="text-muted-foreground">
          <Link href="/photos" className="text-primary-text underline underline-offset-4">
            Unlock your photos
          </Link>{' '}
          to see or change your picture.
        </p>
      ) : (
        <label className="inline-flex h-11 cursor-pointer items-center rounded-sm border border-input px-4 font-medium transition-colors hover:bg-accent has-disabled:opacity-50 has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-primary md:h-10">
          <input type="file" accept="image/*" disabled={saving || !key} onChange={pick} className="sr-only" />
          {saving ? 'Saving…' : 'Change photo'}
        </label>
      )}
    </div>
  );
}

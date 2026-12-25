'use client';

import { useForm } from 'react-hook-form';
import { errorMessage } from '@/core/errors/error-message';
import { Button } from '@/shared/components/ui/button';
import { TextField } from '@/shared/components/ui/field';
import { secretOf } from '../domain/encryption';
import { usePhotoKey } from './photo-provider';

const problems = {
  'wrong-code': 'That code doesn’t open your photos. Check it for typos, and if either of you made a new code, use the newest one.',
  'no-backup':
    'There’s nothing for a code to open yet: your phone hasn’t backed up the key to your photos. In the app, open your relationship profile and get a new recovery code, then enter it here.',
};

export function UnlockPhotos() {
  const { unlock } = usePhotoKey();
  const { register, handleSubmit, setError, formState } = useForm({ defaultValues: { code: '' } });
  const { errors, isSubmitting } = formState;
  const submit = handleSubmit(async ({ code }) => {
    try {
      const problem = await unlock(code);
      if (problem) setError('code', { message: problems[problem] });
    } catch (error) {
      setError('root', { message: errorMessage(error) });
    }
  });
  return (
    <form method="post" noValidate onSubmit={submit} className="grid max-w-prose gap-6 border-t pt-6">
      <div>
        <h2 className="font-serif text-heading font-medium">Unlock your photos</h2>
        <p className="mt-1 text-muted-foreground">
          Your photos are encrypted, and this browser doesn’t have the key yet. Your recovery code opens it, here in the browser; we never
          see the code. Photos stay unlocked until you sign out.
        </p>
      </div>
      <TextField
        label="Recovery code"
        placeholder="ABC123-XXXX-XXXX-XXXX-XXXX"
        autoComplete="off"
        autoCapitalize="characters"
        spellCheck={false}
        className="font-mono uppercase placeholder:normal-case"
        hint="The one you saved when you paired. The app’s relationship profile can make a new one."
        error={errors.code?.message}
        {...register('code', { validate: (v) => !!secretOf(v) || 'That doesn’t look like a recovery code. It has the form ABC123-XXXX-XXXX-XXXX-XXXX.' })}
      />
      {errors.root && (
        <p role="alert" className="text-destructive-text">
          {errors.root.message}
        </p>
      )}
      <Button type="submit" disabled={isSubmitting} className="justify-self-start">
        {isSubmitting ? 'Unlocking…' : 'Unlock photos'}
      </Button>
    </form>
  );
}

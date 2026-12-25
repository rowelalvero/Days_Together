'use client';

import { useForm } from 'react-hook-form';
import { useContainer } from '@/core/di/container-provider';
import { startOver } from '@/core/session/start-over';
import { TextField } from '@/shared/components/ui/field';
import { authErrorMessage } from './auth-error-message';
import { AuthForm } from './auth-form';

/** The phone's `minPasswordLength`. The server's own check is the real one. */
export const minPasswordLength = 8;

export function NewPasswordForm() {
  const { auth } = useContainer();
  const { register, handleSubmit, setError, formState } = useForm<{ password: string; confirmation: string }>();
  const { errors, isSubmitting, isSubmitSuccessful } = formState;

  const submit = handleSubmit(async ({ password }) => {
    try {
      // Trimmed because signing in trims, here and on the phone: a password
      // saved with a space at the end could never be used.
      await auth.setNewPassword(password.trim());
      startOver('/home');
    } catch (error) {
      setError('root', { message: authErrorMessage(error) });
    }
  });

  return (
    <AuthForm
      onSubmit={submit}
      failure={errors.root?.message}
      pending={isSubmitting || isSubmitSuccessful}
      action={{ idle: 'Save password', pending: 'Saving…' }}
    >
      <TextField
        label="New password"
        type="password"
        autoComplete="new-password"
        hint={`At least ${minPasswordLength} characters.`}
        error={errors.password?.message}
        {...register('password', {
          validate: (value) =>
            value.trim().length >= minPasswordLength || `Password must be at least ${minPasswordLength} characters`,
        })}
      />
      <TextField
        label="Confirm new password"
        type="password"
        autoComplete="new-password"
        error={errors.confirmation?.message}
        {...register('confirmation', {
          validate: (value, { password }) => value === password || 'Passwords do not match',
        })}
      />
    </AuthForm>
  );
}

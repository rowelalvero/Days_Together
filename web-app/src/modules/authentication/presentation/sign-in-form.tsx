'use client';

import { useForm } from 'react-hook-form';
import { useContainer } from '@/core/di/container-provider';
import { startOver } from '@/core/session/start-over';
import { TextField } from '@/shared/components/ui/field';
import { authErrorMessage } from './auth-error-message';
import { AuthForm } from './auth-form';
import { EmailField, emailRules } from './email-field';

export function SignInForm() {
  const { auth } = useContainer();
  const { register, handleSubmit, setError, formState } = useForm<{ email: string; password: string }>();
  const { errors, isSubmitting, isSubmitSuccessful } = formState;

  const submit = handleSubmit(async ({ email, password }) => {
    try {
      // Trimmed as on the phone, which also trimmed it when it was chosen.
      await auth.signIn(email.trim(), password.trim());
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
      action={{ idle: 'Sign in', pending: 'Signing in…' }}
    >
      <EmailField field={register('email', emailRules)} error={errors.email?.message} />
      <TextField
        label="Password"
        type="password"
        autoComplete="current-password"
        error={errors.password?.message}
        {...register('password', { validate: (value) => !!value.trim() || 'Please enter your password' })}
      />
    </AuthForm>
  );
}

'use client';

import { useForm } from 'react-hook-form';
import { useContainer } from '@/core/di/container-provider';
import { authErrorMessage } from './auth-error-message';
import { AuthForm } from './auth-form';
import { EmailField, emailRules } from './email-field';

export function ForgotPasswordForm() {
  const { auth } = useContainer();
  const { register, handleSubmit, setError, formState } = useForm<{ email: string }>();
  const { errors, isSubmitting, isSubmitSuccessful } = formState;

  const submit = handleSubmit(async ({ email }) => {
    try {
      await auth.sendPasswordReset(email.trim(), `${window.location.origin}/auth/reset`);
    } catch (error) {
      setError('root', { message: authErrorMessage(error) });
    }
  });

  if (isSubmitSuccessful) {
    // Doesn't say whether the address has an account.
    return (
      <p role="status">
        If that email has an account, a reset link is on its way. Open it in this browser.
      </p>
    );
  }
  return (
    <AuthForm
      onSubmit={submit}
      failure={errors.root?.message}
      pending={isSubmitting}
      action={{ idle: 'Send reset link', pending: 'Sending…' }}
    >
      <EmailField field={register('email', emailRules)} error={errors.email?.message} />
    </AuthForm>
  );
}

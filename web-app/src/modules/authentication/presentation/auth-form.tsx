import type { ReactNode, SubmitEventHandler } from 'react';
import { Button } from '@/shared/components/ui/button';

export function AuthForm({ onSubmit, failure, pending, action, children }: {
  onSubmit: SubmitEventHandler<HTMLFormElement>;
  failure?: string;
  pending: boolean;
  action: { idle: string; pending: string };
  children: ReactNode;
}) {
  return (
    // `post`: sent before the script is ready, a form would otherwise put the
    // password in the address.
    <form method="post" noValidate onSubmit={onSubmit} className="grid gap-4">
      {children}
      {failure && (
        <p role="alert" className="text-destructive-text">
          {failure}
        </p>
      )}
      <Button type="submit" disabled={pending} className="mt-2">
        {pending ? action.pending : action.idle}
      </Button>
    </form>
  );
}

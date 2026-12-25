import type { UseFormRegisterReturn } from 'react-hook-form';
import { TextField } from '@/shared/components/ui/field';

/** The phone's rule. The server decides whether the address is real. */
export const emailRules = {
  validate: (value: string) =>
    !value.trim() ? 'Please enter your email' : value.includes('@') || 'Please enter a valid email',
};

export function EmailField({ field, error }: { field: UseFormRegisterReturn; error?: string }) {
  return <TextField label="Email" type="email" autoComplete="email" error={error} {...field} />;
}

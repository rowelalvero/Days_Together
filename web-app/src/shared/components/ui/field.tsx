import { useId, type ComponentProps, type ReactNode } from 'react';
import { cn } from '@/shared/lib/cn';

const control =
  'w-full rounded-sm border border-input bg-card px-3 text-field text-foreground transition-colors placeholder:text-muted-foreground disabled:cursor-not-allowed disabled:opacity-50 aria-invalid:border-destructive-text';

interface FieldText {
  label: ReactNode;
  hint?: ReactNode;
  /** Shown in place of the hint, and announced with the field. */
  error?: string;
}

function useField({ label, hint, error, id }: FieldText & { id?: string }) {
  const generated = useId();
  const controlId = id ?? generated;
  const noteId = `${controlId}-note`;
  const note = error ?? hint;
  return {
    controlProps: { id: controlId, 'aria-invalid': error ? true : undefined, 'aria-describedby': note ? noteId : undefined },
    wrap: (input: ReactNode) => (
      <div className="grid gap-1.5">
        <label htmlFor={controlId} className="font-medium">
          {label}
        </label>
        {input}
        {note && (
          <p id={noteId} className={cn('text-caption', error ? 'text-destructive-text' : 'text-muted-foreground')}>
            {note}
          </p>
        )}
      </div>
    ),
  };
}

export function TextField({ label, hint, error, className, id, ...props }: ComponentProps<'input'> & FieldText) {
  const { controlProps, wrap } = useField({ label, hint, error, id });
  return wrap(<input className={cn(control, 'h-11 md:h-10', className)} {...props} {...controlProps} />);
}

export function TextAreaField({ label, hint, error, className, id, ...props }: ComponentProps<'textarea'> & FieldText) {
  const { controlProps, wrap } = useField({ label, hint, error, id });
  return wrap(<textarea className={cn(control, 'field-sizing-content min-h-24 py-2', className)} {...props} {...controlProps} />);
}

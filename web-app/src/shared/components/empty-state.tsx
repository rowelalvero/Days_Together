import type { ReactNode } from 'react';

/** Says what will be here and offers the way to start. */
export function EmptyState({ title, children, action }: { title: string; children: ReactNode; action?: ReactNode }) {
  return (
    <div className="grid justify-items-start gap-4 border-t pt-6">
      <div className="max-w-prose">
        <h2 className="font-serif text-heading font-medium">{title}</h2>
        <p className="mt-1 text-muted-foreground">{children}</p>
      </div>
      {action}
    </div>
  );
}

import type { ReactNode } from 'react';

/** The page's one h1, with its main action beside it. */
export function PageHeader({ title, description, action }: { title: string; description?: ReactNode; action?: ReactNode }) {
  return (
    <header className="flex flex-wrap items-end justify-between gap-4 pb-6 md:pb-8">
      <div className="min-w-0 wrap-anywhere">
        <h1 className="font-serif text-display font-medium">{title}</h1>
        {description && <p className="mt-1 text-muted-foreground">{description}</p>}
      </div>
      {action}
    </header>
  );
}

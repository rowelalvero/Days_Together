import type { ReactNode } from 'react';
import { BottomNavigation, SettingsLink, SidebarNavigation } from './navigation';

/** The frame of every signed-in page: a sidebar from 768px, a bottom bar below. */
export function AppShell({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="md:grid md:min-h-dvh md:grid-cols-[14rem_minmax(0,1fr)]">
      <a
        href="#content"
        className="sr-only z-50 rounded-sm bg-popover px-4 py-3 focus:not-sr-only focus:fixed focus:top-3 focus:left-3"
      >
        Skip to content
      </a>

      <aside className="sticky top-0 hidden h-dvh flex-col gap-6 border-r px-3 py-6 md:flex">
        <p className="truncate px-3 font-serif text-heading font-medium">{title}</p>
        <SidebarNavigation />
      </aside>

      <header className="flex items-center justify-between border-b py-1 pr-2 pl-4 md:hidden">
        <p className="truncate font-serif text-title font-medium">{title}</p>
        <SettingsLink />
      </header>

      {/* The bottom padding clears the bar and the phone's home indicator. */}
      <main
        id="content"
        tabIndex={-1}
        className="mx-auto w-full max-w-4xl px-4 pt-6 pb-[calc(5.5rem+env(safe-area-inset-bottom))] outline-none md:px-10 md:py-10"
      >
        {children}
      </main>

      <div className="fixed inset-x-0 bottom-0 z-40 border-t bg-background pb-[env(safe-area-inset-bottom)] md:hidden">
        <BottomNavigation />
      </div>
    </div>
  );
}

import type { ReactNode } from 'react';

/** The pages outside the shared space. */
export default function AuthLayout({ children }: { children: ReactNode }) {
  return (
    <main className="mx-auto grid min-h-dvh w-full max-w-sm content-center px-4 py-10">
      <p className="mb-8 font-serif text-title font-medium text-primary-text">Days Together</p>
      {children}
    </main>
  );
}

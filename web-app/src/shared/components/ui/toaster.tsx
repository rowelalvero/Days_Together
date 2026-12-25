'use client';

import { CircleAlert, CircleCheck } from 'lucide-react';
import { Toaster as Sonner } from 'sonner';
// The library also injects these itself; content-security-policy.ts allows that copy by hash.
import 'sonner/dist/styles.css';

/** Mounted once, in the root layout. Call `toast` from 'sonner'. */
export function Toaster() {
  return (
    <Sonner
      position="top-center"
      icons={{ success: <CircleCheck aria-hidden className="size-4" />, error: <CircleAlert aria-hidden className="size-4" /> }}
      toastOptions={{
        unstyled: true,
        classNames: {
          toast: 'flex w-full items-center gap-3 rounded-md border bg-popover px-4 py-3 font-sans text-body text-foreground',
          description: 'text-caption text-muted-foreground',
          success: '[&_[data-icon]]:text-success-text',
          error: '[&_[data-icon]]:text-destructive-text',
          actionButton: 'ml-auto shrink-0 cursor-pointer whitespace-nowrap font-medium text-primary-text',
        },
      }}
    />
  );
}

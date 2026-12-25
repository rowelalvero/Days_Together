'use client';

import { useSyncExternalStore } from 'react';
import { localToday } from '@/core/dates/wall-clock';

function onReturn(changed: () => void) {
  document.addEventListener('visibilitychange', changed);
  return () => document.removeEventListener('visibilitychange', changed);
}

/** `yyyy-MM-dd` on this device, checked again when the tab is looked at. Null on the server, whose day may differ. */
export function useToday(): string | null {
  return useSyncExternalStore(onReturn, () => localToday(), () => null);
}

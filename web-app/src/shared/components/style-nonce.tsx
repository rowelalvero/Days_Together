'use client';

import { setNonce } from 'get-nonce';

/** Lets the style tags Radix adds (scroll locking) through the page's policy. */
export function StyleNonce({ nonce }: { nonce: string }) {
  if (typeof window !== 'undefined') setNonce(nonce);
  return null;
}

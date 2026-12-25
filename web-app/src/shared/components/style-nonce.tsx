'use client';

import { setNonce } from 'get-nonce';
import { useState } from 'react';

/**
 * Lets the style tags Radix adds (scroll locking) through the page's policy.
 * Set once: a refresh brings a newer nonce, but the policy is still the one
 * the page loaded with.
 */
export function StyleNonce({ nonce }: { nonce: string }) {
  useState(() => {
    if (typeof window !== 'undefined') setNonce(nonce);
  });
  return null;
}

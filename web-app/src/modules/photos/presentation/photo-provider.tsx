'use client';

import { useQuery, useQueryClient } from '@tanstack/react-query';
import { createContext, use, type ReactNode } from 'react';
import { useContainer } from '@/core/di/container-provider';
import type { KeyOwner } from '../domain/photo';

const OwnerContext = createContext<KeyOwner | null>(null);

/** Whose photos these are, for every photo below. */
export function PhotoProvider({ userId, coupleId, children }: KeyOwner & { children: ReactNode }) {
  return <OwnerContext value={{ userId, coupleId }}>{children}</OwnerContext>;
}

/** `key` is undefined while looking, null when the photos are locked. */
export function usePhotoKey() {
  const owner = use(OwnerContext);
  if (!owner) throw new Error('Photos need a PhotoProvider above them');
  const { photoVault } = useContainer();
  const queries = useQueryClient();
  const queryKey = ['photo-key', owner.userId, owner.coupleId];
  const { data: key } = useQuery({
    queryKey,
    // No storage to look in is the same as no key in it.
    queryFn: () => photoVault.savedKey(owner).catch(() => null),
    // Unlocking in one tab unlocks the others when they're looked at. A key
    // that couldn't be stored must not be lost to that.
    staleTime: ({ state }) => (state.data ? Infinity : 0),
  });
  return {
    owner,
    key,
    unlock: async (recoveryCode: string) => {
      const result = await photoVault.unlock(owner, recoveryCode);
      if (typeof result === 'string') return result;
      queries.setQueryData(queryKey, result);
      return null;
    },
  };
}

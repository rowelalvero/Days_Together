'use client';

import { keepPreviousData, useInfiniteQuery, useQuery, useQueryClient } from '@tanstack/react-query';
import { useContainer } from '@/core/di/container-provider';
import type { MemoryCursor } from '../domain/memory';

const pageSize = 30;

export function useMemoryPages(coupleId: string, { withPhotos = false } = {}) {
  const { memories } = useContainer();
  return useInfiniteQuery({
    queryKey: ['memories', 'list', coupleId, { withPhotos }],
    queryFn: ({ pageParam }) => memories.list(coupleId, { after: pageParam, limit: pageSize, withPhotos }),
    initialPageParam: undefined as MemoryCursor | undefined,
    getNextPageParam: (page) => page.next ?? undefined,
  });
}

/** Null when it doesn't exist or isn't this couple's: RLS answers both the same. */
export function useMemory(id: string) {
  const { memories } = useContainer();
  return useQuery({ queryKey: ['memories', 'one', id], queryFn: () => memories.get(id) });
}

/** Whole days on this device's clock, `yyyy-MM-dd`, up to but not including `to`. */
export function useMemoriesBetween(coupleId: string, from: string, to: string) {
  const { memories } = useContainer();
  return useQuery({
    queryKey: ['memories', 'between', coupleId, from, to],
    queryFn: () => memories.listBetween(coupleId, new Date(`${from}T00:00`), new Date(`${to}T00:00`)),
    placeholderData: keepPreviousData,
  });
}

/** After any write: the list and the open memory show the same row. */
export function useRefreshMemories() {
  const queries = useQueryClient();
  return () => queries.invalidateQueries({ queryKey: ['memories'] });
}

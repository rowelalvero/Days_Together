import type { InfiniteData, UseInfiniteQueryResult } from '@tanstack/react-query';
import { useEffect, useState } from 'react';

type Pages = Pick<UseInfiniteQueryResult<InfiniteData<unknown>>, 'data' | 'hasNextPage' | 'isFetching' | 'fetchNextPage'>;

/**
 * "Show older" for a list that also reloads by itself. TanStack Query cancels
 * one for the other: a reload would drop the page asked for, and asking would
 * drop the reload. Here the page waits its turn, and is asked for again.
 */
export function useOlderPages({ data, hasNextPage, isFetching, fetchNextPage }: Pages) {
  const [wanted, setWanted] = useState(0);
  const isLoadingOlder = hasNextPage && wanted > (data?.pages.length ?? 0);
  useEffect(() => {
    if (!isLoadingOlder || isFetching) return;
    void fetchNextPage({ cancelRefetch: false }).then((result) => {
      if (result.isFetchNextPageError) setWanted(0);
    });
  }, [isLoadingOlder, isFetching, fetchNextPage]);
  return { isLoadingOlder, showOlder: () => setWanted((data?.pages.length ?? 0) + 1) };
}

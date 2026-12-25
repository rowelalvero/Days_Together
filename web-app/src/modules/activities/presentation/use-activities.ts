'use client';

import { keepPreviousData, useQuery, useQueryClient } from '@tanstack/react-query';
import { useContainer } from '@/core/di/container-provider';

export function useBucketList(coupleId: string) {
  const { bucketList } = useContainer();
  return useQuery({ queryKey: ['bucket-list', coupleId], queryFn: () => bucketList.list(coupleId) });
}

export function useRefreshBucketList() {
  const queries = useQueryClient();
  return () => queries.invalidateQueries({ queryKey: ['bucket-list'] });
}

export function useCalendarEvents(coupleId: string, range: { from: string; to: string }) {
  const { calendar } = useContainer();
  return useQuery({
    queryKey: ['calendar', coupleId, range.from, range.to],
    queryFn: () => calendar.list(coupleId, range),
    // Keeps the days still while the next month loads.
    placeholderData: keepPreviousData,
  });
}

export function useRefreshCalendar() {
  const queries = useQueryClient();
  return () => queries.invalidateQueries({ queryKey: ['calendar'] });
}

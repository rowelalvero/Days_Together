'use client';

import { useQuery } from '@tanstack/react-query';
import { useContainer } from '@/core/di/container-provider';

export function useDeletionRequests(coupleId: string) {
  const { deletionRequests } = useContainer();
  return useQuery({ queryKey: ['deletion-requests', coupleId], queryFn: () => deletionRequests.list(coupleId) });
}

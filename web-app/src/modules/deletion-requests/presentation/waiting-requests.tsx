'use client';

import Link from 'next/link';
import { useDeletionRequests } from './use-deletion-requests';

/** Shown only when the partner is waiting for an answer. */
export function WaitingRequests({ coupleId, userId, partnerName }: { coupleId: string; userId: string; partnerName: string }) {
  const { data } = useDeletionRequests(coupleId);
  const waiting = data?.filter((r) => r.status === 'pending' && r.authorId === userId).length ?? 0;
  if (waiting === 0) return null;
  return (
    <p className="border-l-2 border-primary pl-4">
      {partnerName} asked to delete {waiting === 1 ? 'something' : `${waiting} things`} you added.{' '}
      <Link href="/settings/deletion-requests" className="font-medium text-primary-text underline underline-offset-4">
        Review
      </Link>
    </p>
  );
}

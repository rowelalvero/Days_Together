'use client';

import { useQueryClient } from '@tanstack/react-query';
import Link from 'next/link';
import { useState, type ReactNode } from 'react';
import { toast } from 'sonner';
import { useContainer } from '@/core/di/container-provider';
import { errorMessage } from '@/core/errors/error-message';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import type { DeletionRequest, DeletionTarget } from '../domain/deletion-request';
import { useDeletionRequests } from './use-deletion-requests';

const nouns: Record<DeletionTarget, string> = {
  timeline_items: 'memory',
  bucket_list: 'bucket list item',
  calendar_events: 'event',
  time_capsules: 'time capsule',
  topic_cards: 'card',
};

export function DeletionRequests({ coupleId, userId, partnerName }: { coupleId: string; userId: string; partnerName: string }) {
  const { deletionActions, deletionRequests } = useContainer();
  const queries = useQueryClient();
  const { data: requests, error, refetch } = useDeletionRequests(coupleId);
  if (!requests) return <QueryStatus what="your requests" error={error} retry={refetch} />;

  const forYou = requests.filter((r) => r.authorId === userId && r.status === 'pending');
  const yours = requests.filter((r) => r.requestedBy === userId);
  const refresh = () => queries.invalidateQueries({ queryKey: ['deletion-requests'] });
  if (forYou.length + yours.length === 0) {
    return (
      <p className="border-t pt-6">
        Nothing is waiting. To remove something {partnerName} added, open it and choose “Ask to delete”.
      </p>
    );
  }
  return (
    <div className="grid gap-10">
      {forYou.length > 0 && (
        <Section title="Waiting for you">
          {forYou.map((r) => (
            <Request key={r.id} request={r} note={`${partnerName} asked to delete your ${nouns[r.target.table]}.`}>
              <Act label="Keep" about={r} act={() => deletionActions.answer(r.id, false)} done={refresh} />
              <ConfirmDialog
                trigger={
                  <Button variant="outline" aria-label={`Delete ${r.itemLabel}`}>
                    Delete
                  </Button>
                }
                title={`Delete this ${nouns[r.target.table]}?`}
                description={`“${r.itemLabel}” goes for both of you. This can’t be undone.`}
                action={{ idle: 'Delete it', pending: 'Deleting…' }}
                onConfirm={async () => {
                  await deletionActions.answer(r.id, true);
                  // The item itself is gone too, from whichever list it was in.
                  await queries.invalidateQueries();
                }}
              />
            </Request>
          ))}
        </Section>
      )}
      {yours.length > 0 && (
        <Section title="You asked">
          {yours.map((r) => {
            const declined = r.status === 'declined';
            return (
              <Request key={r.id} request={r} note={declined ? `${partnerName} kept this ${nouns[r.target.table]}.` : `Waiting for ${partnerName}.`}>
                <Act label={declined ? 'Dismiss' : 'Withdraw'} about={r} act={() => deletionRequests.withdraw(r.id)} done={refresh} />
              </Request>
            );
          })}
        </Section>
      )}
    </div>
  );
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section aria-label={title}>
      <h2 className="border-b pb-2 font-medium text-muted-foreground">{title}</h2>
      <ul>{children}</ul>
    </section>
  );
}

function Request({ request, note, children }: { request: DeletionRequest; note: string; children: ReactNode }) {
  return (
    <li className="flex flex-wrap items-center justify-between gap-3 border-b py-3">
      <div className="min-w-0">
        <p className="font-serif text-title font-medium wrap-anywhere">
          {request.target.table === 'timeline_items' ? (
            <Link href={`/memories/${request.target.id}`} className="underline underline-offset-4">
              {request.itemLabel}
            </Link>
          ) : (
            request.itemLabel
          )}
        </p>
        <p className="text-caption text-muted-foreground">{note}</p>
      </div>
      <div className="flex gap-2">{children}</div>
    </li>
  );
}

function Act({ label, about, act, done }: { label: string; about: DeletionRequest; act: () => Promise<void>; done: () => Promise<void> }) {
  const [pending, setPending] = useState(false);
  const run = async () => {
    setPending(true);
    try {
      await act();
    } catch (error) {
      toast.error(errorMessage(error));
    }
    // Also after a failure: the partner may have answered or withdrawn meanwhile.
    await done();
    setPending(false);
  };
  return (
    <Button variant="outline" disabled={pending} aria-label={`${label} ${about.itemLabel}`} onClick={run}>
      {label}
    </Button>
  );
}

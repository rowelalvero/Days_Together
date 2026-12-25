'use client';

import { Pencil, Pin, PinOff } from 'lucide-react';
import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { toast } from 'sonner';
import { isPartners } from '@/core/authorship';
import { useContainer } from '@/core/di/container-provider';
import { formatDateTime } from '@/core/dates/instant';
import { errorMessage } from '@/core/errors/error-message';
import { AskToDelete } from '@/modules/deletion-requests';
import { Photo, usePhotoKey } from '@/modules/photos';
import type { Member } from '@/modules/workspace';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { EmptyState } from '@/shared/components/empty-state';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { cn } from '@/shared/lib/cn';
import type { Memory } from '../domain/memory';
import { MemoryNotes } from './memory-notes';
import { useMemory, useRefreshMemories } from './use-memories';

export function MemoryDetail({ id, me, partner }: { id: string; me: Member; partner: Member | null }) {
  const { data: memory, error, refetch } = useMemory(id);
  const { key } = usePhotoKey();
  if (memory === undefined) return <QueryStatus what="this memory" error={error} retry={refetch} />;
  if (memory === null) {
    return (
      <EmptyState
        title="This memory is no longer here"
        action={
          <Button asChild variant="outline">
            <Link href="/memories">All memories</Link>
          </Button>
        }
      >
        It may have been deleted.
      </EmptyState>
    );
  }

  const theirs = isPartners(memory.createdBy, me.id);
  const partnerName = partner?.name || 'your partner';
  const photos = memory.photoRefs.length;
  return (
    <div className="grid gap-10">
      <article className="grid gap-6">
        <header>
          <h1 className="font-serif text-display font-medium wrap-anywhere">{memory.title}</h1>
          <p className="mt-2 text-muted-foreground wrap-anywhere">
            <span className="mr-2">{memory.mood}</span>
            <time dateTime={memory.date.toISOString()}>{formatDateTime(memory.date)}</time>
            {memory.location && ` · ${memory.location}`}
            {memory.createdBy && ` · Added by ${theirs ? partnerName : 'you'}`}
          </p>
        </header>
        {memory.description && <p className="max-w-prose whitespace-pre-line wrap-anywhere">{memory.description}</p>}
        {photos > 0 && (
          <div className={cn('grid items-start gap-3', photos > 1 && 'sm:grid-cols-2')}>
            {memory.photoRefs.map((ref, i) => (
              <Photo
                key={ref}
                bucket="timeline"
                photoRef={ref}
                alt={photos === 1 ? `Photo of ${memory.title}` : `Photo ${i + 1} of ${photos} of ${memory.title}`}
                className={cn('min-h-48 w-full rounded-md', photos === 1 && 'max-h-[75dvh] w-auto max-w-full min-w-48 justify-self-start')}
              />
            ))}
          </div>
        )}
        {photos > 0 && key === null && (
          <p>
            <Link href="/photos" className="text-primary-text underline underline-offset-4">
              Unlock your photos
            </Link>{' '}
            to see {photos === 1 ? 'it' : 'them'}.
          </p>
        )}
        <div className="flex flex-wrap gap-2">
          <PinButton memory={memory} />
          {theirs ? (
            <AskToDelete table="timeline_items" id={memory.id} noun="memory" authorName={partnerName} />
          ) : (
            <>
              <Button asChild variant="outline">
                <Link href={`/memories/${memory.id}/edit`}>
                  <Pencil aria-hidden />
                  Edit
                </Link>
              </Button>
              <DeleteButton memory={memory} />
            </>
          )}
        </div>
      </article>
      <MemoryNotes memory={memory} me={me} partner={partner} />
    </div>
  );
}

function PinButton({ memory }: { memory: Memory }) {
  const { memories } = useContainer();
  const refresh = useRefreshMemories();
  const [pending, setPending] = useState(false);
  const toggle = async () => {
    setPending(true);
    try {
      await memories.setPinned(memory.id, !memory.isPinned);
      await refresh();
    } catch (error) {
      toast.error(errorMessage(error));
    } finally {
      setPending(false);
    }
  };
  return (
    <Button variant="outline" disabled={pending} onClick={toggle}>
      {memory.isPinned ? <PinOff aria-hidden /> : <Pin aria-hidden />}
      {memory.isPinned ? 'Unpin' : 'Pin'}
    </Button>
  );
}

function DeleteButton({ memory }: { memory: Memory }) {
  const { memories } = useContainer();
  const router = useRouter();
  const refresh = useRefreshMemories();
  return (
    <ConfirmDialog
      trigger={<Button variant="outline">Delete</Button>}
      title="Delete this memory?"
      description="It goes from both your phones too, with its photos and notes. This can’t be undone."
      action={{ idle: 'Delete memory', pending: 'Deleting…' }}
      onConfirm={async () => {
        await memories.delete(memory.id);
        router.replace('/memories');
        void refresh();
      }}
    />
  );
}

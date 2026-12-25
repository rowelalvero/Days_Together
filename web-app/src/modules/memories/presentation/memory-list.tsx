'use client';

import { Pin } from 'lucide-react';
import Link from 'next/link';
import { formatDay, formatMonth } from '@/core/dates/instant';
import { errorMessage } from '@/core/errors/error-message';
import { EmptyState } from '@/shared/components/empty-state';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { useOlderPages } from '@/shared/hooks/use-older-pages';
import type { Memory } from '../domain/memory';
import { useMemoryPages } from './use-memories';

const count = (n: number, noun: string) => (n > 0 ? `${n} ${noun}${n === 1 ? '' : 's'}` : null);

export function MemoryList({ coupleId }: { coupleId: string }) {
  const pages = useMemoryPages(coupleId);
  const { data, error, refetch, hasNextPage, isFetchNextPageError } = pages;
  const { isLoadingOlder, showOlder } = useOlderPages(pages);
  if (!data) return <QueryStatus what="your memories" error={error} retry={refetch} />;

  const memories = data.pages.flatMap((page) => page.memories);
  if (memories.length === 0) {
    return (
      <EmptyState
        title="Your story begins here"
        action={
          <Button asChild>
            <Link href="/memories/new">Add your first memory</Link>
          </Button>
        }
      >
        A date, a trip, a quiet evening. Memories you add here show on both your phones too.
      </EmptyState>
    );
  }

  return (
    <div className="grid gap-10">
      {[...Map.groupBy(memories, (m) => formatMonth(m.date))].map(([month, items]) => (
        <section key={month} aria-label={month}>
          <h2 className="border-b pb-2 font-medium text-muted-foreground">{month}</h2>
          <ul>
            {items.map((memory) => (
              <Entry key={memory.id} memory={memory} />
            ))}
          </ul>
        </section>
      ))}
      {hasNextPage && (
        <div className="grid justify-items-start gap-2">
          {isFetchNextPageError && (
            <p role="alert" className="text-destructive-text">
              {errorMessage(error)}
            </p>
          )}
          <Button variant="outline" disabled={isLoadingOlder} onClick={showOlder}>
            {isLoadingOlder ? 'Loading…' : 'Show older memories'}
          </Button>
        </div>
      )}
    </div>
  );
}

function Entry({ memory }: { memory: Memory }) {
  const details = [memory.location, count(memory.photoRefs.length, 'photo'), count(memory.comments.length, 'note')].filter(Boolean);
  return (
    <li className="relative grid grid-cols-[4rem_minmax(0,1fr)] gap-x-4 border-b py-4 transition-colors hover:bg-accent md:grid-cols-[5rem_minmax(0,1fr)_auto]">
      <time dateTime={memory.date.toISOString()} className="pt-1 font-mono text-caption text-muted-foreground">
        {formatDay(memory.date)}
      </time>
      <div className="min-w-0">
        <h3 className="font-serif text-heading font-medium wrap-anywhere">
          {/* The link covers the row, but reads as the title alone. */}
          <Link href={`/memories/${memory.id}`} className="after:absolute after:inset-0">
            {memory.title}
          </Link>
        </h3>
        {memory.description && <p className="mt-1 line-clamp-2 wrap-anywhere text-muted-foreground">{memory.description}</p>}
        {details.length > 0 && <p className="mt-2 text-caption wrap-anywhere text-muted-foreground">{details.join(' · ')}</p>}
      </div>
      <p className="col-start-2 flex items-center gap-2 pt-1 max-md:order-last md:col-start-3 md:self-start">
        <span>{memory.mood}</span>
        {memory.isPinned && <Pin aria-label="Pinned" className="size-4 text-primary-text" />}
      </p>
    </li>
  );
}

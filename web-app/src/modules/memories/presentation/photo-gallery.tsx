'use client';

import Link from 'next/link';
import { formatMonth } from '@/core/dates/instant';
import { errorMessage } from '@/core/errors/error-message';
import { Photo, UnlockPhotos, usePhotoKey } from '@/modules/photos';
import { EmptyState } from '@/shared/components/empty-state';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { useOlderPages } from '@/shared/hooks/use-older-pages';
import { useMemoryPages } from './use-memories';

/** Every memory's photos, newest first. Each leads to its memory. */
export function PhotoGallery({ coupleId }: { coupleId: string }) {
  const { key } = usePhotoKey();
  const pages = useMemoryPages(coupleId, { withPhotos: true });
  const { data, error, refetch, hasNextPage, isFetchNextPageError } = pages;
  const { isLoadingOlder, showOlder } = useOlderPages(pages);
  if (key === null) return <UnlockPhotos />;
  if (!data || !key) return <QueryStatus what="your photos" error={error} retry={refetch} />;

  const memories = data.pages.flatMap((page) => page.memories);
  if (memories.length === 0) {
    return (
      <EmptyState
        title="No photos yet"
        action={
          <Button asChild>
            <Link href="/memories/new">Add a memory</Link>
          </Button>
        }
      >
        Photos you add to a memory, here or on your phones, gather on this page.
      </EmptyState>
    );
  }
  return (
    <div className="grid gap-10">
      {[...Map.groupBy(memories, (m) => formatMonth(m.date))].map(([month, items]) => (
        <section key={month} aria-label={month}>
          <h2 className="pb-3 font-medium text-muted-foreground">{month}</h2>
          <ul className="grid grid-cols-3 gap-1 sm:gap-2 md:grid-cols-4">
            {items.flatMap((memory) =>
              memory.photoRefs.map((ref, i) => (
                <li key={ref}>
                  <Link href={`/memories/${memory.id}`} className="block transition-opacity hover:opacity-85">
                    <Photo
                      bucket="timeline"
                      photoRef={ref}
                      alt={memory.title + (memory.photoRefs.length > 1 ? `, photo ${i + 1} of ${memory.photoRefs.length}` : '')}
                      className="aspect-square w-full rounded-sm object-cover"
                    />
                  </Link>
                </li>
              )),
            )}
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
            {isLoadingOlder ? 'Loading…' : 'Show older photos'}
          </Button>
        </div>
      )}
    </div>
  );
}

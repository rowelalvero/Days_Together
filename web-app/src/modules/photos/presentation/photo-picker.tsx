'use client';

import { X } from 'lucide-react';
import { useState, type ChangeEvent } from 'react';
import { useContainer } from '@/core/di/container-provider';
import { Button } from '@/shared/components/ui/button';
import { usePhotoKey } from './photo-provider';
import { BlobImage, Photo } from './photo';
import { prepareImage } from './prepare-image';

const maxPhotos = 3;
const maxSize = 2048;

interface Draft {
  id: string;
  /** Where it is stored; absent until uploaded. */
  ref?: string;
  picture?: Blob;
}

/** A memory's photos while it is being edited. */
export function usePhotoDrafts(itemId: string, stored: string[]) {
  const { photoVault } = useContainer();
  const { owner, key } = usePhotoKey();
  const [drafts, setDrafts] = useState<Draft[]>(() => stored.map((ref) => ({ id: ref, ref })));
  return {
    drafts,
    locked: !key,
    add: (pictures: Blob[]) => setDrafts((now) => [...now, ...pictures.map((picture) => ({ id: crypto.randomUUID(), picture }))].slice(0, maxPhotos)),
    remove: (id: string) => setDrafts((now) => now.filter((d) => d.id !== id)),
    /** Uploads the new ones, and gives every photo's path. Trying again uploads only what's left. */
    upload: async (): Promise<string[]> => {
      const refs: string[] = [];
      for (const { id, ref, picture } of drafts) {
        // The phone's naming, with its microseconds.
        const path = ref ?? `couples/${owner.coupleId}/timeline/${itemId}_${Date.now() * 1000}_${refs.length}.jpg`;
        if (!ref) {
          await photoVault.add(key!, 'timeline', path, picture!);
          setDrafts((now) => now.map((d) => (d.id === id ? { ...d, ref: path } : d)));
        }
        refs.push(path);
      }
      return refs;
    },
  };
}

export function PhotoPicker({ drafts, locked, add, remove }: ReturnType<typeof usePhotoDrafts>) {
  const [failure, setFailure] = useState<string>();
  const room = maxPhotos - drafts.length;
  const pick = async (event: ChangeEvent<HTMLInputElement>) => {
    const files = [...(event.target.files ?? [])];
    // Lets the same file be picked again after removing it.
    event.target.value = '';
    const results = await Promise.allSettled(files.slice(0, room).map((file) => prepareImage(file, maxSize)));
    add(results.flatMap((r) => (r.status === 'fulfilled' ? [r.value] : [])));
    setFailure(
      results.some((r) => r.status === 'rejected')
        ? 'This browser can’t read one of those files. Choose a JPEG, PNG or WebP picture.'
        : files.length > room
          ? `A memory holds ${maxPhotos} photos, so the rest were left out.`
          : undefined,
    );
  };
  return (
    <fieldset>
      <legend className="mb-1.5 font-medium">Photos</legend>
      {drafts.length > 0 && (
        <ul className="mb-3 grid grid-cols-3 gap-3">
          {drafts.map(({ id, ref, picture }, i) => {
            const alt = `Photo ${i + 1}${i === 0 ? ', the cover' : ''}`;
            const look = 'aspect-square w-full rounded-sm object-cover';
            return (
              <li key={id} className="relative">
                {picture ? <BlobImage blob={picture} alt={alt} className={look} /> : <Photo bucket="timeline" photoRef={ref!} alt={alt} className={look} />}
                <Button variant="outline" size="icon" aria-label={`Remove photo ${i + 1}`} className="absolute top-1 right-1 bg-background" onClick={() => remove(id)}>
                  <X aria-hidden />
                </Button>
              </li>
            );
          })}
        </ul>
      )}
      {locked ? (
        <p className="text-muted-foreground">
          Photos are locked in this browser.{' '}
          <a href="/photos" target="_blank" className="text-primary-text underline underline-offset-4">
            Unlock them in a new tab
          </a>
          , then come back to add some.
        </p>
      ) : (
        room > 0 && (
          <label className="inline-flex h-11 cursor-pointer items-center rounded-sm border border-input px-4 font-medium transition-colors hover:bg-accent has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-primary md:h-10">
            <input type="file" accept="image/*" multiple={room > 1} onChange={pick} className="sr-only" />
            Add photos
          </label>
        )
      )}
      <p role="status" className="mt-1.5 text-caption text-muted-foreground">
        {failure ?? (locked ? '' : `Up to ${maxPhotos}. The first is the cover.`)}
      </p>
    </fieldset>
  );
}

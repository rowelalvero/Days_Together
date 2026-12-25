'use client';

import { useQuery } from '@tanstack/react-query';
import { ImageOff, Lock } from 'lucide-react';
import { useCallback, useState } from 'react';
import { useContainer } from '@/core/di/container-provider';
import { cn } from '@/shared/lib/cn';
import { storedPath, type PhotoBucket } from '../domain/photo';
import { usePhotoKey } from './photo-provider';

/** A picture held in memory. */
export function BlobImage({ blob, alt, className }: { blob: Blob; alt: string; className?: string }) {
  const show = useCallback(
    (image: HTMLImageElement) => {
      const url = URL.createObjectURL(blob);
      image.src = url;
      return () => URL.revokeObjectURL(url);
    },
    [blob],
  );
  // next/image fetches by URL on the server, which can't open these.
  // eslint-disable-next-line @next/next/no-img-element
  return <img ref={show} alt={alt} className={className} />;
}

function useStoredPhoto(bucket: PhotoBucket, photoRef: string | null, wanted: boolean) {
  const { photoVault } = useContainer();
  const { key } = usePhotoKey();
  const path = photoRef && storedPath(bucket, photoRef);
  const { data, error } = useQuery({
    queryKey: ['photo', bucket, path],
    queryFn: () => photoVault.open(key!, bucket, path!),
    enabled: wanted && !!key && !!path,
    // A stored photo never changes; a new one has a new path.
    staleTime: Infinity,
  });
  return { photo: data, key, missing: error !== null || !path };
}

/** Someone's picture, or their initial while it is locked or there is none. Stands beside their name. */
export function Avatar({ name, avatarRef, className }: { name: string | null; avatarRef: string | null; className?: string }) {
  const { photo } = useStoredPhoto('avatars', avatarRef, true);
  const look = cn('size-10 shrink-0 rounded-full', className);
  if (photo) return <BlobImage blob={photo} alt="" className={cn(look, 'object-cover')} />;
  return (
    <span aria-hidden className={cn(look, 'grid place-items-center bg-accent font-serif text-title font-medium')}>
      {name?.trim() ? [...name.trim()][0]!.toUpperCase() : '?'}
    </span>
  );
}

/** One stored photo, downloaded and opened once it is near the screen. */
export function Photo({ bucket, photoRef, alt, className }: { bucket: PhotoBucket; photoRef: string; alt: string; className?: string }) {
  const [near, setNear] = useState(false);
  const { photo, key, missing } = useStoredPhoto(bucket, photoRef, near);
  const watch = useCallback((element: HTMLDivElement) => {
    const observer = new IntersectionObserver(([entry]) => entry?.isIntersecting && setNear(true), { rootMargin: '300px' });
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  if (photo) return <BlobImage blob={photo} alt={alt} className={className} />;
  const Icon = missing ? ImageOff : Lock;
  const state = missing ? 'This photo can’t be opened' : key === null ? 'Locked' : null;
  return (
    <div ref={watch} role="img" aria-label={state ? `${alt}. ${state}.` : alt} className={cn('grid min-h-24 place-content-center justify-items-center gap-2 bg-accent p-2', className)}>
      {state && (
        <>
          <Icon aria-hidden className="size-5 text-muted-foreground" />
          <span className="text-center text-caption text-muted-foreground">{state}</span>
        </>
      )}
    </div>
  );
}

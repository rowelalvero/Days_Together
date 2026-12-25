'use client';

import Link from 'next/link';
import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { isPartners } from '@/core/authorship';
import { useContainer } from '@/core/di/container-provider';
import { formatDateTime } from '@/core/dates/instant';
import { AppError } from '@/core/errors/app-error';
import { QueryStatus } from '@/shared/components/query-status';
import type { Memory } from '../domain/memory';
import { MemoryForm } from './memory-form';
import { useMemory, useRefreshMemories } from './use-memories';

export function EditMemory({ id, userId }: { id: string; userId: string }) {
  const { data: memory, error, refetch } = useMemory(id);
  if (memory === undefined) return <QueryStatus what="this memory" error={error} retry={refetch} />;
  if (memory === null || isPartners(memory.createdBy, userId)) {
    return (
      <p>
        {memory ? 'Only the person who added this memory can edit it.' : 'This memory is no longer here.'}{' '}
        <Link href={memory ? `/memories/${id}` : '/memories'} className="text-primary-text underline underline-offset-4">
          Go back
        </Link>
      </p>
    );
  }
  return <Editor opened={memory} />;
}

/** Mounted once: a refetch while typing must change neither the fields nor the version the edit started from. */
function Editor({ opened }: { opened: Memory }) {
  const { memories } = useContainer();
  const router = useRouter();
  const refresh = useRefreshMemories();
  const [original] = useState(opened);
  const [base, setBase] = useState(original);
  const newer = base === original ? null : base;
  const href = `/memories/${base.id}`;

  return (
    <MemoryForm
      id={original.id}
      memory={original}
      cancelHref={href}
      action={newer ? 'Save over it' : 'Save changes'}
      notice={newer && <Newer memory={newer} />}
      onSave={async (content) => {
        try {
          await memories.update(base.id, base.version, content);
        } catch (error) {
          if (error instanceof AppError && error.kind === 'conflict') {
            const latest = await memories.get(base.id);
            if (!latest) throw new AppError('not-found');
            setBase(latest);
          }
          throw error;
        }
        void refresh();
        router.push(href);
      }}
    />
  );
}

/** What saving now would replace. */
function Newer({ memory }: { memory: Memory }) {
  return (
    <section aria-label="The version saved elsewhere" className="grid gap-1 border-l-2 border-primary pl-4">
      <p className="font-medium">Saved on another device while you were editing:</p>
      <p className="font-serif text-heading wrap-anywhere">{memory.title}</p>
      {memory.description && <p className="whitespace-pre-line wrap-anywhere">{memory.description}</p>}
      <p className="text-caption text-muted-foreground">
        {[memory.mood, formatDateTime(memory.date), memory.location].filter(Boolean).join(' · ')}
      </p>
    </section>
  );
}

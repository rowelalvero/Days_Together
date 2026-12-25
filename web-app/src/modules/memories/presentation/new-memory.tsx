'use client';

import { useRouter } from 'next/navigation';
import { useState } from 'react';
import { useContainer } from '@/core/di/container-provider';
import { MemoryForm } from './memory-form';
import { useRefreshMemories } from './use-memories';

export function NewMemory({ coupleId }: { coupleId: string }) {
  const { memoryActions } = useContainer();
  const router = useRouter();
  const refresh = useRefreshMemories();
  // Kept across attempts, so trying again can't add the memory twice.
  const [id] = useState(() => crypto.randomUUID());

  return (
    <MemoryForm
      id={id}
      cancelHref="/memories"
      action="Save memory"
      onSave={async (content) => {
        await memoryActions.share(coupleId, { id, ...content });
        void refresh();
        router.push(`/memories/${id}`);
      }}
    />
  );
}

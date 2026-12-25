'use client';

import Link from 'next/link';
import { formatDay } from '@/core/dates/instant';
import { QueryStatus } from '@/shared/components/query-status';
import { useMemoryPages } from './use-memories';

export function RecentMemories({ coupleId }: { coupleId: string }) {
  const { data, error, refetch } = useMemoryPages(coupleId);
  if (!data) return <QueryStatus what="your memories" error={error} retry={refetch} />;
  const recent = data.pages[0]!.memories.slice(0, 4);
  if (recent.length === 0) {
    return (
      <p className="text-muted-foreground">
        None yet.{' '}
        <Link href="/memories/new" className="text-primary-text underline underline-offset-4">
          Add your first memory
        </Link>
      </p>
    );
  }
  return (
    <ul>
      {recent.map((m) => (
        <li key={m.id} className="relative flex items-baseline justify-between gap-4 border-b py-3 transition-colors hover:bg-accent">
          <Link href={`/memories/${m.id}`} className="min-w-0 font-serif text-title font-medium wrap-anywhere after:absolute after:inset-0">
            {m.title}
          </Link>
          <time dateTime={m.date.toISOString()} className="shrink-0 font-mono text-caption text-muted-foreground">
            {formatDay(m.date)}
          </time>
        </li>
      ))}
    </ul>
  );
}

'use client';

import { useQueryClient } from '@tanstack/react-query';
import { useRouter } from 'next/navigation';
import { createContext, use, useEffect, useState, type ReactNode } from 'react';
import { useContainer } from '@/core/di/container-provider';
import type { LiveTable, Viewer } from './live-feed';

/** The queries each table feeds, by the first part of their key. Null: the server renders it. */
const queryOf: Record<LiveTable, string | null> = {
  timeline_items: 'memories',
  bucket_list: 'bucket-list',
  calendar_events: 'calendar',
  love_notes: 'chat',
  daily_questions: 'daily-question',
  deletion_requests: 'deletion-requests',
  couples: null,
  users: null,
};

const LiveContext = createContext<{ isLive: boolean; present: ReadonlySet<string> }>({ isLive: false, present: new Set() });

/** Reloads what is on screen when either partner changes it, on any device. */
export function LiveProvider({ userId, coupleId, children }: Viewer & { children: ReactNode }) {
  const { live } = useContainer();
  const queries = useQueryClient();
  const router = useRouter();
  const [isLive, setLive] = useState(false);
  const [present, setPresent] = useState<ReadonlySet<string>>(new Set());

  useEffect(() => {
    const stale = new Set<string | null>();
    let timer: ReturnType<typeof setTimeout> | undefined;
    // One action can change many rows, such as a new order of the bucket list.
    const reload = (...keys: (string | null)[]) => {
      for (const key of keys) stale.add(key);
      clearTimeout(timer);
      timer = setTimeout(() => {
        for (const key of stale) {
          if (key === null) router.refresh();
          else void queries.invalidateQueries({ queryKey: [key] });
        }
        stale.clear();
      }, 100);
    };
    const viewer = { userId, coupleId };
    const unfollow = live.follow(viewer, {
      onLive: (now) => {
        setLive(now);
        if (now) reload(...Object.values(queryOf));
      },
      onChange: (table, row) => {
        // The table also holds every stroke of a scrapbook drawing.
        if (table === 'love_notes' && row.type && row.type !== 'chat') return;
        reload(queryOf[table]);
      },
    });
    const leave = live.meet(viewer, setPresent);
    return () => {
      clearTimeout(timer);
      unfollow();
      leave();
    };
  }, [live, queries, router, userId, coupleId]);

  return <LiveContext value={{ isLive, present }}>{children}</LiveContext>;
}

/** False while changes aren't arriving. */
export const useIsLive = () => use(LiveContext).isLive;

/** Says when the partner has the app or this site open. */
export function Online({ userId, label = 'Online' }: { userId: string | undefined; label?: string }) {
  const { present } = use(LiveContext);
  if (!userId || !present.has(userId)) return null;
  return (
    <span className="ml-1 inline-flex items-center gap-1.5 font-sans text-caption font-normal text-muted-foreground">
      <span aria-hidden className="size-2 rounded-full bg-primary" />
      {label}
    </span>
  );
}

// @vitest-environment jsdom
import { QueryClientProvider, useQuery } from '@tanstack/react-query';
import { act, render, screen, waitFor } from '@testing-library/react';
import { expect, test, vi } from 'vitest';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { createQueryClient } from '@/core/query/query-provider';
import type { LiveListener } from './live-feed';
import { LiveProvider, Online, useIsLive } from './live-provider';

const router = vi.hoisted(() => ({ refresh: vi.fn() }));
vi.mock('next/navigation', () => ({ useRouter: () => router }));

function start() {
  const loads = { memories: vi.fn(async () => 1), chat: vi.fn(async () => 1), photo: vi.fn(async () => 1) };
  const stop = vi.fn();
  let feed!: LiveListener;
  let present!: (ids: ReadonlySet<string>) => void;
  const follow = vi.fn((_: unknown, listener: LiveListener) => {
    feed = listener;
    return stop;
  });
  const meet = (_: unknown, on: typeof present) => {
    present = on;
    return stop;
  };
  function Page() {
    useQuery({ queryKey: ['memories', 'list'], queryFn: loads.memories });
    useQuery({ queryKey: ['chat', 'list'], queryFn: loads.chat });
    useQuery({ queryKey: ['photo', 'a'], queryFn: loads.photo, staleTime: Infinity });
    return <p>{useIsLive() ? 'live' : 'not live'}</p>;
  }
  router.refresh.mockClear();
  const view = render(
    <ContainerContext value={fakeContainer({ live: { follow, meet } })}>
      <QueryClientProvider client={createQueryClient(0)}>
        <LiveProvider userId="ana" coupleId="c">
          <Page />
          <Online userId="ben" />
        </LiveProvider>
      </QueryClientProvider>
    </ContainerContext>,
  );
  const counts = () => [loads.memories.mock.calls.length, loads.chat.mock.calls.length, loads.photo.mock.calls.length, router.refresh.mock.calls.length];
  return { view, stop, follow, counts, feed: () => feed, present: (...ids: string[]) => act(() => present(new Set(ids))) };
}
const settle = () => act(() => new Promise((r) => setTimeout(r, 200)));

test('a change reloads only what shows it, once for a burst', async () => {
  const { counts, feed } = start();
  await settle();
  expect(counts()).toEqual([1, 1, 1, 0]);
  for (let i = 0; i < 5; i++) feed().onChange('timeline_items', { id: `${i}` });
  await settle();
  expect(counts()).toEqual([2, 1, 1, 0]);
  feed().onChange('users', { id: 'ben' });
  await settle();
  expect(counts()).toEqual([2, 1, 1, 1]);
});

test('scrapbook strokes leave the chat alone; messages and deletes do not', async () => {
  const { counts, feed } = start();
  await settle();
  feed().onChange('love_notes', { type: 'doodle' });
  await settle();
  expect(counts()[1]).toBe(1);
  feed().onChange('love_notes', { type: 'chat' });
  await settle();
  expect(counts()[1]).toBe(2);
  // A delete doesn't say which it was.
  feed().onChange('love_notes', {});
  await settle();
  expect(counts()[1]).toBe(3);
});

test('each time the feed comes alive everything is loaded again, except photos', async () => {
  const { counts, feed } = start();
  await settle();
  act(() => feed().onLive(true));
  expect(screen.getByText('live')).toBeDefined();
  await settle();
  expect(counts()).toEqual([2, 2, 1, 1]);
  act(() => feed().onLive(false));
  expect(screen.getByText('not live')).toBeDefined();
  await settle();
  expect(counts()).toEqual([2, 2, 1, 1]);
  act(() => feed().onLive(true));
  await settle();
  expect(counts()).toEqual([3, 3, 1, 2]);
});

test('only the partner counts as online, and leaving stops both', async () => {
  const { view, stop, follow, present } = start();
  present('ana');
  expect(screen.queryByText('Online')).toBeNull();
  present('ana', 'ben');
  expect(screen.getByText('Online')).toBeDefined();
  present('ana');
  expect(screen.queryByText('Online')).toBeNull();
  expect(follow).toHaveBeenCalledOnce();
  view.unmount();
  await waitFor(() => expect(stop).toHaveBeenCalledTimes(2));
});

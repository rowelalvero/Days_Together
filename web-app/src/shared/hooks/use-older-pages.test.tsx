// @vitest-environment jsdom
import { QueryClient, QueryClientProvider, useInfiniteQuery } from '@tanstack/react-query';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { expect, test } from 'vitest';
import { useOlderPages } from './use-older-pages';

/** Pages 0, 1 and 2, each answered when the test says so. */
async function start() {
  const asked: { page: number; answer: (error?: Error) => Promise<void> }[] = [];
  let version = 'a';
  const load = (page: number) =>
    new Promise<string>((resolve, reject) => {
      asked.push({ page, answer: (error) => act(async () => (error ? reject(error) : resolve(`${version}${page}`))) });
    });
  function List() {
    const query = useInfiniteQuery({
      queryKey: ['list'],
      queryFn: ({ pageParam }) => load(pageParam),
      initialPageParam: 0,
      getNextPageParam: (_, __, last) => (last < 2 ? last + 1 : undefined),
    });
    const { isLoadingOlder, showOlder } = useOlderPages(query);
    return (
      <>
        <p>{query.data?.pages.join(' ')}</p>
        {query.hasNextPage && <button disabled={isLoadingOlder} onClick={showOlder}>older</button>}
      </>
    );
  }
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(<QueryClientProvider client={client}><List /></QueryClientProvider>);
  const next = async (page: number) => {
    await waitFor(() => expect(asked[0]?.page).toBe(page));
    return asked.shift()!;
  };
  await (await next(0)).answer();
  await screen.findByText('a0');
  return {
    asked,
    next,
    older: () => fireEvent.click(screen.getByRole('button')),
    reload: () => {
      version = 'b';
      void act(() => void client.invalidateQueries({ queryKey: ['list'] }));
    },
  };
}

test('a reload that lands on an older page being loaded does not lose it', async () => {
  const { next, older, reload } = await start();
  older();
  await next(1);
  reload();
  await (await next(0)).answer();
  await (await next(1)).answer();
  await screen.findByText('b0 b1');
});

test('asking for an older page does not lose a reload under way', async () => {
  const { next, older, reload } = await start();
  reload();
  const reloading = await next(0);
  older();
  await reloading.answer();
  await (await next(1)).answer();
  await screen.findByText('b0 b1');
});

test('each press loads one page; a failed one stops and can be pressed again', async () => {
  const { asked, next, older } = await start();
  older();
  await (await next(1)).answer(new Error('no'));
  await waitFor(() => expect(screen.getByRole<HTMLButtonElement>('button').disabled).toBe(false));
  expect(asked).toEqual([]);
  older();
  await (await next(1)).answer();
  await screen.findByText('a0 a1');
  expect(asked).toEqual([]);
  older();
  await (await next(2)).answer();
  await screen.findByText('a0 a1 a2');
  expect(screen.queryByRole('button')).toBeNull();
});

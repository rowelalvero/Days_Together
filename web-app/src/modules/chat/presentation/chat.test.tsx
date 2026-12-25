// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeAll, expect, test, vi } from 'vitest';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { isScrapbookNote, type ChatMessage, type OutgoingMessage } from '../domain/chat';
import { Chat } from '..';

const ana = { id: 'ana', name: 'Ana', avatarRef: null };
const ben = { id: 'ben', name: 'Ben', avatarRef: null };
const at = (minute: number) => new Date(2026, 4, 12, 9, minute);
const message = (id: string, senderId: string, minute: number): ChatMessage => ({ id, senderId, content: `text ${id}`, createdAt: at(minute) });
const stored = ({ id, senderId, content }: OutgoingMessage): ChatMessage => ({ id, senderId, content, createdAt: at(30) });

// jsdom has no scrolling.
beforeAll(() => {
  Element.prototype.scrollTo = () => {};
});

function show(chat: Partial<Ports['chat']>, notify = vi.fn(async () => {})) {
  render(
    <ContainerContext value={fakeContainer({ chat, notices: { notify } })}>
      <QueryClientProvider client={createQueryClient(0)}>
        <Chat coupleId="c" me={ana} partner={ben} />
      </QueryClientProvider>
    </ContainerContext>,
  );
  return notify;
}
const write = async (text: string) => {
  const field = await screen.findByLabelText('Message');
  fireEvent.change(field, { target: { value: text } });
  fireEvent.keyDown(field, { key: 'Enter' });
};
const texts = () => [...screen.getByRole('log').querySelectorAll('p.rounded-md')].map((p) => p.textContent);

test('reads oldest to newest, one time per group, and only yours can be deleted', async () => {
  show({ list: async () => ({ messages: [message('4', 'ana', 20), message('3', 'ben', 4), message('2', 'ben', 2), message('1', 'ana', 0)], next: null }) });
  await screen.findByText('text 1');
  expect(texts()).toEqual(['You: text 1', 'Ben: text 2', 'Ben: text 3', 'You: text 4']);
  expect(document.querySelectorAll('time')).toHaveLength(3);
  expect(screen.getAllByRole('button', { name: 'Delete message' })).toHaveLength(2);
  expect(screen.queryByRole('button', { name: 'Show older messages' })).toBeNull();
});

test('messages go one at a time, in the order written, and the partner is told', async () => {
  const onServer: ChatMessage[] = [];
  let release = () => {};
  const send = vi.fn(async (_: string, m: OutgoingMessage) => {
    if (m.content === 'one') await new Promise<void>((done) => (release = done));
    onServer.unshift(stored(m));
    return stored(m);
  });
  const notify = show({ list: async () => ({ messages: [...onServer], next: null }), send });
  await write('one');
  await write('two');
  await waitFor(() => expect(screen.getAllByText('Sending…')).toHaveLength(2));
  expect(send).toHaveBeenCalledOnce();
  release();
  await waitFor(() => expect(screen.queryByText('Sending…')).toBeNull());
  expect(texts()).toEqual(['You: one', 'You: two']);
  expect(notify.mock.calls).toEqual([['chatMessage'], ['chatMessage']]);
});

test('one that fails stays, and is sent again with the same id', async () => {
  const send = vi.fn(async (_: string, m: OutgoingMessage) => stored(m)).mockRejectedValueOnce(new AppError('rate-limited'));
  const notify = show({ list: async () => ({ messages: send.mock.calls.length > 1 ? [stored(send.mock.calls[1]![1])] : [], next: null }), send });
  await write('  hello  ');
  expect((await screen.findByRole('alert')).textContent).toMatch(/Not sent. That's a lot/);
  expect(notify).not.toHaveBeenCalled();
  fireEvent.click(screen.getByRole('button', { name: 'Send again' }));
  await waitFor(() => expect(screen.queryByRole('alert')).toBeNull());
  await waitFor(() => expect(texts()).toEqual(['You: hello']));
  expect(send.mock.calls[1]![1].id).toBe(send.mock.calls[0]![1].id);
});

test('a failed one can be discarded; blank ones and half-typed words are not sent', async () => {
  const send = vi.fn().mockRejectedValue(new AppError('offline'));
  show({ list: async () => ({ messages: [], next: null }), send });
  await write('   ');
  const field = screen.getByLabelText('Message');
  fireEvent.change(field, { target: { value: 'にほ' } });
  fireEvent.keyDown(field, { key: 'Enter', isComposing: true });
  fireEvent.keyDown(field, { key: 'Enter', shiftKey: true });
  expect(send).not.toHaveBeenCalled();
  await write('oops');
  fireEvent.click(await screen.findByRole('button', { name: 'Discard' }));
  await waitFor(() => expect(texts()).toEqual([]));
});

test('scrapbook references, old and new', () => {
  expect(['scrapbook:42', '[scrapbook]:42'].every(isScrapbookNote)).toBe(true);
  expect(['scrapbook:', 'my scrapbook:42', 'hello'].some(isScrapbookNote)).toBe(false);
});

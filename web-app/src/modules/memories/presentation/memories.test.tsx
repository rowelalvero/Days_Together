// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import type { ReactNode } from 'react';
import { beforeEach, expect, test, vi } from 'vitest';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { PhotoProvider } from '@/modules/photos';
import { EditMemory, MemoryDetail, MemoryList, NewMemory, type Memory } from '..';

const router = vi.hoisted(() => ({ push: vi.fn(), replace: vi.fn() }));
vi.mock('next/navigation', () => ({ useRouter: () => router }));
beforeEach(() => {
  vi.clearAllMocks();
  // jsdom has none.
  vi.stubGlobal('IntersectionObserver', class { observe() {} disconnect() {} });
});

const ana = { id: 'ana', name: 'Ana', avatarRef: null };
const ben = { id: 'ben', name: 'Ben', avatarRef: null };
const memory: Memory = {
  id: 'm1', title: 'Beach', description: 'Sun', location: 'Baler', date: new Date(2026, 2, 1, 8, 30, 15), mood: '🥳',
  photoRefs: ['p1'], isPinned: false, createdBy: 'ana', comments: [], version: 3,
};
const show = (ui: ReactNode, ports: { [P in keyof Ports]?: Partial<Ports[P]> }) =>
  render(
    <ContainerContext value={fakeContainer(ports)}>
      <QueryClientProvider client={createQueryClient(0)}>
        <PhotoProvider userId="ana" coupleId="c">
          {ui}
        </PhotoProvider>
      </QueryClientProvider>
    </ContainerContext>,
  );
const type = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } });
const press = (name: string) => fireEvent.click(screen.getByRole('button', { name }));

test('an empty list offers the first memory; a failed one offers another try', async () => {
  show(<MemoryList coupleId="c" />, { memories: { list: async () => ({ memories: [], next: null }) } });
  expect((await screen.findByRole('link', { name: 'Add your first memory' })).getAttribute('href')).toBe('/memories/new');

  const list = vi.fn().mockRejectedValueOnce(new AppError('offline')).mockResolvedValue({ memories: [memory], next: null });
  show(<MemoryList coupleId="c" />, { memories: { list } });
  expect((await screen.findByRole('alert')).textContent).toMatch(/Can't reach the server/);
  press('Try again');
  expect(await screen.findByRole('link', { name: 'Beach' })).toBeDefined();
});

test('older memories follow the first page, from where it ended', async () => {
  const next = { date: 'd', id: 'm1' };
  const list = vi.fn().mockResolvedValueOnce({ memories: [memory], next }).mockResolvedValueOnce({ memories: [{ ...memory, id: 'm0', title: 'Older' }], next: null });
  show(<MemoryList coupleId="c" />, { memories: { list } });
  fireEvent.click(await screen.findByRole('button', { name: 'Show older memories' }));
  expect(await screen.findByRole('link', { name: 'Older' })).toBeDefined();
  expect(list).toHaveBeenLastCalledWith('c', expect.objectContaining({ after: next }));
  expect(screen.queryByRole('button', { name: 'Show older memories' })).toBeNull();
});

test('a new memory needs a title and a sensible date', async () => {
  const create = vi.fn();
  show(<NewMemory coupleId="c" />, { memories: { create } });
  type('Title', '   ');
  type('When', '1999-12-31T10:00');
  press('Save memory');
  expect(await screen.findByText('Give this memory a title')).toBeDefined();
  expect(screen.getByText('Choose a date from 2000 on')).toBeDefined();
  type('When', `${new Date().getFullYear() + 2}-01-01T10:00`);
  expect(await screen.findByText('Choose a date within the next year')).toBeDefined();
  expect(create).not.toHaveBeenCalled();
});

test('trying again after a failure sends the same memory, then tells the partner once', async () => {
  const create = vi.fn().mockRejectedValueOnce(new AppError('offline')).mockResolvedValue(undefined);
  const notify = vi.fn(async () => {});
  show(<NewMemory coupleId="c" />, { memories: { create }, notices: { notify } });
  type('Title', ' Beach ');
  press('Save memory');
  expect((await screen.findByRole('alert')).textContent).toMatch(/Can't reach/);
  expect(notify).not.toHaveBeenCalled();
  press('Save memory');
  await waitFor(() => expect(router.push).toHaveBeenCalled());
  const [first, second] = create.mock.calls.map(([, sent]) => sent);
  expect(second.id).toBe(first.id);
  expect(second).toMatchObject({ title: 'Beach', location: null, mood: '😍', photoRefs: [] });
  expect(notify).toHaveBeenCalledExactlyOnceWith('memoryAdded', first.id);
});

test('an edit keeps what it did not touch: photos, and the seconds of the date', async () => {
  const update = vi.fn(async () => {});
  show(<EditMemory id="m1" userId="ana" />, { memories: { get: async () => memory, update } });
  await screen.findByLabelText('Title');
  type('Title', 'Beach day');
  press('Save changes');
  await waitFor(() => expect(router.push).toHaveBeenCalledWith('/memories/m1'));
  expect(update).toHaveBeenCalledWith('m1', 3, { title: 'Beach day', description: 'Sun', location: 'Baler', date: memory.date, mood: '🥳', photoRefs: ['p1'] });
});

test('a conflicting edit shows the newer version and overwrites it only when asked again', async () => {
  const newer = { ...memory, title: 'From the phone', version: 4 };
  const get = vi.fn().mockResolvedValueOnce(memory).mockResolvedValue(newer);
  const update = vi.fn().mockRejectedValueOnce(new AppError('conflict')).mockResolvedValue(undefined);
  show(<EditMemory id="m1" userId="ana" />, { memories: { get, update } });
  await screen.findByLabelText('Title');
  type('Title', 'From the web');
  press('Save changes');
  expect(await screen.findByText('From the phone')).toBeDefined();
  expect(screen.getByLabelText('Title')).toHaveProperty('value', 'From the web');
  expect(router.push).not.toHaveBeenCalled();
  press('Save over it');
  await waitFor(() => expect(update).toHaveBeenLastCalledWith('m1', 4, expect.objectContaining({ title: 'From the web' })));
});

test("a partner's memory can't be edited or deleted, only asked about", async () => {
  const request = vi.fn(async () => ({ alreadyPending: false }));
  const notify = vi.fn(async () => {});
  show(<MemoryDetail id="m1" me={ben} partner={ana} />, { memories: { get: async () => memory }, deletionRequests: { request }, notices: { notify } });
  await screen.findByRole('heading', { name: 'Beach' });
  expect(screen.queryByRole('link', { name: 'Edit' })).toBeNull();
  expect(screen.queryByRole('button', { name: 'Delete' })).toBeNull();
  press('Ask to delete');
  fireEvent.click(within(await screen.findByRole('dialog')).getByRole('button', { name: 'Send request' }));
  await waitFor(() => expect(notify).toHaveBeenCalledWith('deletionRequested'));
  expect(request).toHaveBeenCalledWith('timeline_items', 'm1');

  show(<EditMemory id="m1" userId="ben" />, { memories: { get: async () => memory } });
  expect(await screen.findByText(/Only the person who added this memory/)).toBeDefined();
});

test('a failed delete stays in the dialog and says why', async () => {
  show(<MemoryDetail id="m1" me={ana} partner={ben} />, { memories: { get: async () => memory, delete: async () => { throw new AppError('forbidden'); } } });
  fireEvent.click(await screen.findByRole('button', { name: 'Delete' }));
  fireEvent.click(await screen.findByRole('button', { name: 'Delete memory' }));
  expect((await screen.findByRole('alert')).textContent).toMatch(/can't change/);
  expect(router.replace).not.toHaveBeenCalled();
});

test('notes: pinned first, only your own can be deleted, and a failed one keeps its words', async () => {
  const note = (id: string, authorId: string | null, isPinned = false, hour = 1) => ({ id, authorId, authorName: 'Old name', content: `note ${id}`, date: new Date(2026, 2, 1, hour), isPinned });
  const addComment = vi.fn().mockRejectedValueOnce(new AppError('rate-limited')).mockResolvedValue(undefined);
  const notify = vi.fn(async () => {});
  show(<MemoryDetail id="m1" me={ana} partner={ben} />, {
    memories: { get: async () => ({ ...memory, comments: [note('a', 'ana', false, 1), note('b', 'ben', false, 2), note('c', 'ben', true, 0), note('d', null, false, 3)] }), addComment },
    notices: { notify },
  });
  const items = within(await screen.findByRole('region', { name: 'Notes' })).getAllByRole('listitem');
  expect(items.map((li) => /note \w/.exec(li.textContent)![0])).toEqual(['note c', 'note d', 'note b', 'note a']);
  expect(items.map((li) => !!within(li).queryByRole('button', { name: 'Delete note' }))).toEqual([false, true, false, true]);
  expect(items[2]!.textContent).toMatch(/^Ben/);
  expect(items[3]!.textContent).toMatch(/^You/);

  type('Add a note', ' so good ');
  press('Add note');
  expect(await screen.findByText(/a lot in a short time/)).toBeDefined();
  expect(screen.getByLabelText('Add a note')).toHaveProperty('value', ' so good ');
  press('Add note');
  await waitFor(() => expect(notify).toHaveBeenCalledExactlyOnceWith('memoryNote', 'm1'));
  expect(addComment).toHaveBeenLastCalledWith('m1', expect.objectContaining({ content: 'so good', authorName: 'Ana' }));
});

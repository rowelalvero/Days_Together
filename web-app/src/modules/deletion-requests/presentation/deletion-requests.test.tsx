// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { expect, test, vi } from 'vitest';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { DeletionRequests, WaitingRequests, type DeletionRequest } from '..';

const request = (id: string, by: 'ana' | 'ben', status: DeletionRequest['status'] = 'pending'): DeletionRequest => ({
  id, itemLabel: `Item ${id}`, target: { table: 'calendar_events', id: `t${id}` }, requestedBy: by, authorId: by === 'ana' ? 'ben' : 'ana', status, createdAt: new Date(0),
});
function show(ports: Partial<Ports['deletionRequests']>, ui = <DeletionRequests coupleId="c" userId="ana" partnerName="Ben" />) {
  const notify = vi.fn(async () => {});
  render(
    <ContainerContext value={fakeContainer({ deletionRequests: ports, notices: { notify } })}>
      <QueryClientProvider client={createQueryClient(0)}>{ui}</QueryClientProvider>
    </ContainerContext>,
  );
  return notify;
}

test('deleting asks first; keeping answers at once; both tell the partner', async () => {
  const resolve = vi.fn(async () => {});
  const notify = show({ list: async () => [request('1', 'ben'), request('2', 'ben')], resolve });
  fireEvent.click(await screen.findByRole('button', { name: 'Delete Item 1' }));
  const dialog = within(await screen.findByRole('dialog'));
  expect(resolve).not.toHaveBeenCalled();
  fireEvent.click(dialog.getByRole('button', { name: 'Delete it' }));
  await waitFor(() => expect(resolve).toHaveBeenCalledWith('1', true));
  await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
  fireEvent.click(screen.getByRole('button', { name: 'Keep Item 2' }));
  await waitFor(() => expect(resolve).toHaveBeenCalledWith('2', false));
  await waitFor(() => expect(notify.mock.calls).toEqual([['deletionApproved'], ['deletionDeclined']]));
});

test('what you asked can be withdrawn or dismissed, never answered', async () => {
  const withdraw = vi.fn(async () => {});
  show({ list: async () => [request('1', 'ana'), request('2', 'ana', 'declined'), request('3', 'ben', 'declined')], withdraw });
  fireEvent.click(await screen.findByRole('button', { name: 'Withdraw Item 1' }));
  await waitFor(() => expect(withdraw).toHaveBeenCalledWith('1'));
  expect(screen.getByRole('button', { name: 'Dismiss Item 2' })).toBeDefined();
  expect(screen.queryByRole('button', { name: /Delete|Keep/ })).toBeNull();
  // One you already declined is the partner's to dismiss.
  expect(screen.queryByText('Item 3')).toBeNull();
});

test('a failed answer reads the list again and tells nobody', async () => {
  const list = vi.fn(async () => [request('1', 'ben')]);
  const notify = show({ list, resolve: () => Promise.reject(new AppError('not-found')) });
  fireEvent.click(await screen.findByRole('button', { name: 'Keep Item 1' }));
  await waitFor(() => expect(list).toHaveBeenCalledTimes(2));
  expect(notify).not.toHaveBeenCalled();
});

test('the home notice counts only what waits for you', async () => {
  const waiting = <WaitingRequests coupleId="c" userId="ana" partnerName="Ben" />;
  show({ list: async () => [request('1', 'ben'), request('2', 'ana'), request('3', 'ben', 'declined')] }, waiting);
  expect((await screen.findByText(/asked to delete something/)).textContent).toMatch(/^Ben asked/);
});

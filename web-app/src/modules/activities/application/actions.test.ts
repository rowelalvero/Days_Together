import { expect, test, vi } from 'vitest';
import { AppError } from '@/core/errors/app-error';
import type { BucketItem } from '../domain/activity';
import { BucketListActions } from './bucket-list-actions';

const item = (id: string, order: number): BucketItem => ({ id, title: id, order, isCompleted: false, completedAt: null, scheduledAt: null, createdBy: null });
function setup(overrides = {}) {
  const items = { list: vi.fn(), create: vi.fn(async () => {}), update: vi.fn(async () => {}), setCompleted: vi.fn(async () => {}), setOrder: vi.fn(async () => {}), delete: vi.fn(async () => {}), ...overrides };
  const notify = vi.fn(async () => {});
  return { items, notify, actions: new BucketListActions(items, { notify }) };
}

test('ticking off tells the partner; unticking does not', async () => {
  const { actions, notify } = setup();
  await actions.setCompleted('a', null);
  expect(notify).not.toHaveBeenCalled();
  await actions.setCompleted('a', { date: '2026-12-25', hour: 9, minute: 0 });
  expect(notify).toHaveBeenCalledExactlyOnceWith('bucketListCompleted', 'a');
});

test('reordering writes only the places that changed', async () => {
  const { actions, items } = setup();
  await actions.reorder([item('a', 0), item('c', 2), item('b', 1), item('d', 3)]);
  expect(items.setOrder.mock.calls).toEqual([['c', 1], ['b', 2]]);
});

test('deleting closes the gap, and a failure there does not undo or hide the delete', async () => {
  const list = [item('a', 0), item('b', 1), item('c', 2)];
  const { actions, items, notify } = setup({ setOrder: vi.fn(async () => { throw new AppError('offline'); }) });
  await expect(actions.delete('a', list)).resolves.toBeUndefined();
  expect(items.setOrder).toHaveBeenCalledWith('b', 0);
  expect(notify).toHaveBeenCalledExactlyOnceWith('bucketListDeleted', 'a');
});

test('a write that fails tells nobody', async () => {
  const { actions, notify } = setup({ delete: async () => { throw new AppError('forbidden'); }, create: async () => { throw new AppError('offline'); } });
  await expect(actions.delete('a', [])).rejects.toThrow();
  await expect(actions.add('c', { id: 'a', title: 't', scheduledAt: null, order: 0 })).rejects.toThrow();
  expect(notify).not.toHaveBeenCalled();
});

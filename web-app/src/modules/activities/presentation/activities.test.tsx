// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import type { ReactNode } from 'react';
import { expect, test, vi } from 'vitest';
import { localToday } from '@/core/dates/wall-clock';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { BucketList, Calendar, type BucketItem, type CalendarEvent } from '..';

const ana = { id: 'ana', name: 'Ana', avatarRef: null };
const ben = { id: 'ben', name: 'Ben', avatarRef: null };
const item: BucketItem = { id: 'b1', title: 'See the aurora', isCompleted: false, completedAt: null, scheduledAt: null, order: 4, createdBy: 'ben' };
const event: CalendarEvent = { id: 'e1', title: 'Dentist', description: null, date: localToday(), time: { hour: 9, minute: 30 }, type: 'other', isRecurringYearly: true, createdBy: 'ana' };

const show = (ui: ReactNode, ports: { [P in keyof Ports]?: Partial<Ports[P]> }) =>
  render(
    <ContainerContext value={fakeContainer(ports)}>
      <QueryClientProvider client={createQueryClient(0)}>{ui}</QueryClientProvider>
    </ContainerContext>,
  );
const bucket = (ports: Partial<Ports['bucketList']>) => show(<BucketList coupleId="c" me={ana} partner={ben} />, { bucketList: { list: async () => [item], ...ports } });
const calendar = (ports: Partial<Ports['calendar']>, memories = {}) =>
  show(<Calendar coupleId="c" startDate={null} me={ana} partner={ben} />, { calendar: { list: async () => [event], ...ports }, memories: { listBetween: async () => [], ...memories }, bucketList: { list: async () => [] } });
const dialog = async () => within(await screen.findByRole('dialog'));

test('an adventure needs words, and a date still to come', async () => {
  const create = vi.fn(async () => {});
  bucket({ create });
  fireEvent.click(await screen.findByRole('button', { name: 'Add adventure' }));
  const form = await dialog();
  fireEvent.change(form.getByLabelText('Date (optional)'), { target: { value: '2020-01-01' } });
  fireEvent.click(form.getByRole('button', { name: 'Add to list' }));
  expect(await form.findByText('Describe your adventure')).toBeDefined();
  expect(form.getByText('Choose today or later')).toBeDefined();
  expect(create).not.toHaveBeenCalled();

  fireEvent.change(form.getByLabelText('What do you want to do?'), { target: { value: ' Learn to sail ' } });
  fireEvent.change(form.getByLabelText('Date (optional)'), { target: { value: '' } });
  fireEvent.click(form.getByRole('button', { name: 'Add to list' }));
  // After the last one, whatever the gaps.
  await waitFor(() => expect(create).toHaveBeenCalledWith('c', { id: expect.any(String), title: 'Learn to sail', scheduledAt: null, order: 5 }));
  await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
});

test("the partner's adventure: its date can change, its words can't", async () => {
  const update = vi.fn(async () => {});
  bucket({ update });
  expect(await screen.findByRole('button', { name: 'Ask to delete See the aurora' })).toBeDefined();
  expect(screen.queryByRole('button', { name: 'Delete See the aurora' })).toBeNull();
  fireEvent.click(screen.getByRole('button', { name: 'Edit See the aurora' }));
  const form = await dialog();
  expect(form.getByLabelText('What do you want to do?')).toHaveProperty('readOnly', true);
  fireEvent.change(form.getByLabelText('Date (optional)'), { target: { value: '2099-05-01' } });
  fireEvent.click(form.getByRole('button', { name: 'Save changes' }));
  await waitFor(() => expect(update).toHaveBeenCalledWith('b1', { scheduledAt: { date: '2099-05-01', hour: 0, minute: 0 } }));
});

test('an event edit keeps what the form does not show', async () => {
  const update = vi.fn(async () => {});
  calendar({ update });
  fireEvent.click(await screen.findByRole('button', { name: 'Edit Dentist' }));
  const form = await dialog();
  fireEvent.change(form.getByLabelText('Time (optional)'), { target: { value: '' } });
  fireEvent.click(form.getByRole('button', { name: 'Save changes' }));
  await waitFor(() => expect(update).toHaveBeenCalledWith({ id: 'e1', title: 'Dentist', description: null, date: event.date, time: null, type: 'other', isRecurringYearly: true }));
});

test('an event with no title or an impossible date is refused, and a failed save keeps the form', async () => {
  const create = vi.fn().mockRejectedValue(new AppError('offline'));
  calendar({ create });
  fireEvent.click(await screen.findByRole('button', { name: 'Add event' }));
  const form = await dialog();
  fireEvent.change(form.getByLabelText('Date', { selector: '[type=date]' }), { target: { value: '1999-12-31' } });
  fireEvent.click(form.getByRole('button', { name: 'Add event' }));
  expect(await form.findByText('Give this event a title')).toBeDefined();
  expect(form.getByText('Choose a date between 2000 and 2100')).toBeDefined();
  expect(create).not.toHaveBeenCalled();
  fireEvent.change(form.getByLabelText('Title'), { target: { value: 'Picnic' } });
  fireEvent.change(form.getByLabelText('Date', { selector: '[type=date]' }), { target: { value: '2026-05-01' } });
  fireEvent.click(form.getByRole('button', { name: 'Add event' }));
  expect((await form.findByRole('alert')).textContent).toMatch(/Can't reach/);
  expect(form.getByLabelText('Title')).toHaveProperty('value', 'Picnic');
});

test('what loaded still shows when another part of the month did not', async () => {
  calendar({}, { listBetween: async () => { throw new AppError('offline'); } });
  expect(await screen.findByText('Dentist')).toBeDefined();
  expect((await screen.findByRole('alert')).textContent).toMatch(/Some of this month didn’t load/);
});

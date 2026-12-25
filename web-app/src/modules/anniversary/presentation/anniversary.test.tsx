// @vitest-environment jsdom
import { fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { expect, test, vi } from 'vitest';
import { addDays, localToday } from '@/core/dates/wall-clock';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { Anniversary } from '..';

const refresh = vi.fn();
vi.mock('next/navigation', () => ({ useRouter: () => ({ refresh }) }));

const show = (setStart: () => Promise<void>, start: { date: string; hour: number; minute: number } | null = null) =>
  render(
    <ContainerContext value={fakeContainer({ anniversary: { setStart } })}>
      <Anniversary coupleId="c" start={start} />
    </ContainerContext>,
  );

test('with no date it asks for one; a day still to come is refused, a real one saved', async () => {
  const setStart = vi.fn(async () => {});
  show(setStart);
  fireEvent.click(screen.getByRole('button', { name: 'Set the date' }));
  const form = within(await screen.findByRole('dialog'));
  fireEvent.click(form.getByRole('button', { name: 'Save date' }));
  expect(await form.findByText('Choose a day up to today')).toBeDefined();
  fireEvent.change(form.getByLabelText('Date'), { target: { value: addDays(localToday(), 1) } });
  fireEvent.click(form.getByRole('button', { name: 'Save date' }));
  await waitFor(() => expect(form.getByText('Choose a day up to today')).toBeDefined());
  expect(setStart).not.toHaveBeenCalled();

  fireEvent.change(form.getByLabelText('Date'), { target: { value: '2024-05-12' } });
  fireEvent.change(form.getByLabelText('Time (optional)'), { target: { value: '18:30' } });
  fireEvent.click(form.getByRole('button', { name: 'Save date' }));
  await waitFor(() => expect(setStart).toHaveBeenCalledWith('c', { date: '2024-05-12', hour: 18, minute: 30 }));
  await waitFor(() => expect(screen.queryByRole('dialog')).toBeNull());
  expect(refresh).toHaveBeenCalledOnce();
});

test('a failed save says so and keeps the form', async () => {
  show(() => Promise.reject(new AppError('offline')), { date: addDays(localToday(), -1), hour: 0, minute: 0 });
  expect(screen.getByText('day together')).toBeDefined();
  fireEvent.click(screen.getByRole('button', { name: 'Change date' }));
  const form = within(await screen.findByRole('dialog'));
  fireEvent.click(form.getByRole('button', { name: 'Save date' }));
  expect((await form.findByRole('alert')).textContent).toMatch(/Can't reach/);
});

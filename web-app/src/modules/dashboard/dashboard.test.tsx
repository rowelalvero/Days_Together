// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { expect, test, vi } from 'vitest';
import { localToday } from '@/core/dates/wall-clock';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { dailyQuestions, questionFor } from './domain/daily-question';
import { DailyQuestionCard } from '.';

const ana = { id: 'ana', name: 'Ana', avatarRef: null };
const ben = { id: 'ben', name: 'Ben', avatarRef: null };
function show(ports: Partial<Ports['dailyQuestions']>) {
  const notify = vi.fn(async () => {});
  render(
    <ContainerContext value={fakeContainer({ dailyQuestions: ports, notices: { notify } })}>
      <QueryClientProvider client={createQueryClient(0)}>
        <DailyQuestionCard coupleId="c" me={ana} partner={ben} />
      </QueryClientProvider>
    </ContainerContext>,
  );
  return notify;
}
const share = (text: string) => {
  fireEvent.change(screen.getByLabelText('Your answer'), { target: { value: text } });
  fireEvent.click(screen.getByRole('button', { name: 'Share answer' }));
};

test('the question goes by the day of the year, from January 1 as day 0', () => {
  expect(questionFor('2026-01-01')).toBe(dailyQuestions[0]);
  expect(questionFor('2026-01-11')).toBe(dailyQuestions[0]);
  expect(questionFor('2026-12-31')).toBe(dailyQuestions[4]);
  expect(questionFor('2028-12-31')).toBe(dailyQuestions[5]);
});

test("the partner's answer stays hidden until yours is in; the question is the one they answered", async () => {
  const get = vi.fn<Ports['dailyQuestions']['get']>(async () => ({ question: 'An older question?', answers: { ben: 'Your laugh' } }));
  const answer = vi.fn(async () => ({ ben: 'Your laugh', ana: 'The rain' }));
  const notify = show({ get, answer });
  expect(await screen.findByText('Ben has answered. Answer to see what they wrote.')).toBeDefined();
  expect(screen.queryByText('Your laugh')).toBeNull();
  get.mockResolvedValue({ question: 'An older question?', answers: { ben: 'Your laugh', ana: 'The rain' } });
  share(' The rain ');
  expect(await screen.findByText('Your laugh')).toBeDefined();
  expect(answer).toHaveBeenCalledWith(localToday(), 'An older question?', 'The rain');
  expect(notify).toHaveBeenCalledExactlyOnceWith('promptCompleted');
});

test('an empty answer is refused, and a failed one keeps its words and tells nobody', async () => {
  const answer = vi.fn().mockRejectedValue(new AppError('offline'));
  const notify = show({ get: async () => null, answer });
  expect(await screen.findByText(questionFor(localToday()))).toBeDefined();
  share('  ');
  expect(await screen.findByText('Write something first')).toBeDefined();
  expect(answer).not.toHaveBeenCalled();
  share('Everything');
  expect(await screen.findByText(/Can't reach/)).toBeDefined();
  expect(screen.getByLabelText('Your answer')).toHaveProperty('value', 'Everything');
  await waitFor(() => expect(notify).not.toHaveBeenCalled());
});

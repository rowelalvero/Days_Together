// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import type { ReactNode } from 'react';
import { expect, test, vi } from 'vitest';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { PhotoProvider } from '@/modules/photos';
import { ProfileActions } from './application/profile-actions';
import { notificationFeatures, type NotificationPreferences } from './domain/settings';
import { NotificationSettings, ProfileForm } from '.';

const router = vi.hoisted(() => ({ refresh: vi.fn() }));
vi.mock('next/navigation', () => ({ useRouter: () => router }));

const saved: NotificationPreferences = {
  muteAll: false, quietHours: true, quietStart: '22:00', quietEnd: '07:00', timezone: 'Asia/Manila',
  features: Object.fromEntries(notificationFeatures.map((f) => [f, true])) as NotificationPreferences['features'],
};
const show = (ui: ReactNode, settings: Partial<Ports['settings']>) =>
  render(
    <ContainerContext value={fakeContainer({ settings })}>
      <QueryClientProvider client={createQueryClient(0)}>
        <PhotoProvider userId="ana" coupleId="c">
          {ui}
        </PhotoProvider>
      </QueryClientProvider>
    </ContainerContext>,
  );
const on = (name: string) => (screen.getByRole('switch', { name }) as HTMLInputElement).checked;

test('a switch writes only itself', async () => {
  const change = vi.fn(async () => {});
  show(<NotificationSettings userId="ana" />, { getNotificationPreferences: async () => saved, changeNotificationPreferences: change });
  fireEvent.click(await screen.findByRole('switch', { name: 'Chat' }));
  await waitFor(() => expect(on('Chat')).toBe(false));
  expect(change).toHaveBeenCalledExactlyOnceWith('ana', { features: { chat: false } });
  expect(on('Calendar')).toBe(true);
});

test('a change the server refuses goes back; one made meanwhile stays', async () => {
  let refuse = () => {};
  const change = vi.fn(async () => {});
  change.mockImplementationOnce(() => new Promise((_, reject) => (refuse = () => reject(new AppError('offline')))));
  show(<NotificationSettings userId="ana" />, { getNotificationPreferences: async () => saved, changeNotificationPreferences: change });
  fireEvent.click(await screen.findByRole('switch', { name: 'Chat' }));
  await waitFor(() => expect(on('Chat')).toBe(false));
  fireEvent.click(screen.getByRole('switch', { name: 'Calendar' }));
  await waitFor(() => expect(on('Calendar')).toBe(false));
  // In order: the second waits for the first.
  expect(change).toHaveBeenCalledOnce();
  refuse();
  await waitFor(() => expect(on('Chat')).toBe(true));
  expect(on('Calendar')).toBe(false);
  await waitFor(() => expect(change).toHaveBeenLastCalledWith('ana', { features: { calendar: false } }));
});

test('quiet hours save when the field is left, and an emptied one keeps its time', async () => {
  const change = vi.fn(async () => {});
  show(<NotificationSettings userId="ana" />, { getNotificationPreferences: async () => saved, changeNotificationPreferences: change });
  const from = await screen.findByLabelText('From');
  fireEvent.change(from, { target: { value: '' } });
  fireEvent.blur(from);
  expect(from).toHaveProperty('value', '22:00');
  expect(change).not.toHaveBeenCalled();
  fireEvent.change(from, { target: { value: '23:15' } });
  expect(change).not.toHaveBeenCalled();
  fireEvent.blur(from);
  await waitFor(() => expect(change).toHaveBeenCalledWith('ana', { quietStart: '23:15' }));
});

test('a name is trimmed and required, and a failure is said by the field', async () => {
  const updateProfile = vi.fn(async () => {});
  show(<ProfileForm me={{ id: 'ana', name: 'Ana', avatarRef: null }} />, { updateProfile });
  const save = () => fireEvent.click(screen.getByRole('button', { name: 'Save name' }));
  const type = (value: string) => fireEvent.change(screen.getByLabelText('Your name'), { target: { value } });
  expect(screen.getByLabelText('Your name')).toHaveProperty('value', 'Ana');
  type('  ');
  save();
  expect(await screen.findByText('Enter a name')).toBeDefined();
  expect(updateProfile).not.toHaveBeenCalled();
  type(' Anya ');
  save();
  await waitFor(() => expect(updateProfile).toHaveBeenCalledWith('ana', { name: 'Anya' }));
  await waitFor(() => expect(router.refresh).toHaveBeenCalled());
  updateProfile.mockRejectedValueOnce(new AppError('offline'));
  type('Ann');
  save();
  expect(await screen.findByText(/Can't reach/)).toBeDefined();
});

test('a profile photo is uploaded before the profile points to it, and a failed upload changes nothing', async () => {
  const order: string[] = [];
  const settings = { updateProfile: vi.fn(async () => void order.push('profile')), getNotificationPreferences: vi.fn(), changeNotificationPreferences: vi.fn() };
  const add = vi.fn(async () => void order.push('upload'));
  const notify = vi.fn(async () => {});
  const actions = new ProfileActions(settings, { add }, { notify });
  const owner = { userId: 'ana', coupleId: 'c' };
  await actions.setPhoto(owner, {} as CryptoKey, new Blob());
  expect(order).toEqual(['upload', 'profile']);
  expect(settings.updateProfile).toHaveBeenCalledWith('ana', { avatarRef: expect.stringMatching(/^couples\/c\/avatars\/ana_\d{13}\.jpg$/) });
  expect(notify).toHaveBeenCalledExactlyOnceWith('profilePhotoUpdated');

  add.mockRejectedValueOnce(new AppError('offline'));
  await expect(actions.setPhoto(owner, {} as CryptoKey, new Blob())).rejects.toThrow();
  expect(settings.updateProfile).toHaveBeenCalledOnce();
  expect(notify).toHaveBeenCalledOnce();
});

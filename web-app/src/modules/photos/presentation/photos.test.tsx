// @vitest-environment jsdom
import { QueryClientProvider } from '@tanstack/react-query';
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, expect, test, vi } from 'vitest';
import type { Ports } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { createQueryClient } from '@/core/query/query-provider';
import { encryptPhoto } from '../domain/encryption';
import { Photo, PhotoPicker, PhotoProvider, UnlockPhotos, usePhotoDrafts } from '..';
import { prepareImage } from './prepare-image';

vi.mock('./prepare-image', () => ({ prepareImage: vi.fn() }));

const newKey = () => crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
const code = 'ABC123-K7M2-Q9XP-4HTR-W8ZN';
const path = 'couples/c/timeline/m_1_0.jpg';

beforeEach(() => {
  // jsdom has neither; everything counts as on screen.
  vi.stubGlobal('IntersectionObserver', class { constructor(seen: (e: object[]) => void) { this.observe = () => seen([{ isIntersecting: true }]); } observe: () => void; disconnect() {} });
  URL.createObjectURL = vi.fn(() => 'blob:photo');
  URL.revokeObjectURL = vi.fn();
});

const show = (ui: React.ReactNode, ports: { [P in keyof Ports]?: Partial<Ports[P]> }) =>
  render(
    <ContainerContext value={fakeContainer(ports)}>
      <QueryClientProvider client={createQueryClient(0)}>
        <PhotoProvider userId="ana" coupleId="c">
          {ui}
        </PhotoProvider>
      </QueryClientProvider>
    </ContainerContext>,
  );
const unlock = (value: string) => {
  fireEvent.change(screen.getByLabelText('Recovery code'), { target: { value } });
  fireEvent.click(screen.getByRole('button', { name: 'Unlock photos' }));
};
const picture = <Photo bucket="timeline" photoRef={path} alt="Lanterns" />;

test('locked photos are not fetched; the right code opens them and the key is kept', async () => {
  const key = await newKey();
  const download = vi.fn(async () => encryptPhoto(key, new Uint8Array([1])));
  const save = vi.fn(async () => {});
  const open = vi.fn(async () => key);
  show(<>{picture}<UnlockPhotos /></>, { photoFiles: { download, getSealedBackup: async () => 'sealed' }, photoKeyOpener: { open }, photoKeys: { save } });
  expect(await screen.findByRole('img', { name: 'Lanterns. Locked.' })).toBeDefined();
  expect(download).not.toHaveBeenCalled();
  unlock(code);
  await waitFor(() => expect(screen.getByAltText('Lanterns')).toHaveProperty('src', 'blob:photo'));
  expect(open).toHaveBeenCalledWith({ backup: 'sealed', recoveryCode: code, coupleId: 'c' });
  expect(save).toHaveBeenCalledWith({ userId: 'ana', coupleId: 'c' }, key);
  expect(download).toHaveBeenCalledExactlyOnceWith('timeline', path);
});

test('says what is wrong: the shape, the code, no backup, or no connection', async () => {
  const getSealedBackup = vi.fn<() => Promise<string | null>>(async () => 'sealed');
  show(<UnlockPhotos />, { photoFiles: { getSealedBackup }, photoKeyOpener: { open: async () => null } });
  unlock('hello');
  expect(await screen.findByText(/doesn’t look like a recovery code/)).toBeDefined();
  expect(getSealedBackup).not.toHaveBeenCalled();
  unlock(code);
  expect(await screen.findByText(/doesn’t open your photos/)).toBeDefined();
  getSealedBackup.mockResolvedValueOnce(null);
  unlock(code);
  expect(await screen.findByText(/hasn’t backed up the key/)).toBeDefined();
  getSealedBackup.mockRejectedValueOnce(new AppError('offline'));
  unlock(code);
  expect((await screen.findByRole('alert')).textContent).toMatch(/Can't reach/);
});

test('a photo that does not authenticate is never put on screen', async () => {
  const [key, other] = [await newKey(), await newKey()];
  show(picture, { photoKeys: { load: async () => key }, photoFiles: { download: () => encryptPhoto(other, new Uint8Array([1])) } });
  expect(await screen.findByRole('img', { name: 'Lanterns. This photo can’t be opened.' })).toBeDefined();
  expect(URL.createObjectURL).not.toHaveBeenCalled();
});

let upload: () => Promise<string[]>;
function Editing({ stored }: { stored: string[] }) {
  const photos = usePhotoDrafts('m', stored);
  return (
    <>
      <PhotoPicker {...photos} />
      <button type="button" onClick={() => { upload = photos.upload; }}>
        take
      </button>
    </>
  );
}
const pick = (...names: string[]) => fireEvent.change(screen.getByLabelText('Add photos'), { target: { files: names.map((n) => new File(['x'], n)) } });
const save = () => {
  fireEvent.click(screen.getByText('take'));
  return act(() => upload().catch((e: unknown) => e));
};

test('adds up to three, keeps the order, and trying again uploads only what is left', async () => {
  const key = await newKey();
  const files = vi.fn<Ports['photoFiles']['upload']>(async () => {});
  vi.mocked(prepareImage).mockImplementation(async (file) => file);
  show(<Editing stored={[path, 'couples/c/timeline/gone.jpg']} />, { photoKeys: { load: async () => key }, photoFiles: { download: () => encryptPhoto(key, new Uint8Array([1])), upload: files } });
  await screen.findByLabelText('Add photos');
  fireEvent.click(screen.getByRole('button', { name: 'Remove photo 2' }));
  pick('a.png', 'b.png', 'c.png');
  expect(await screen.findByText(/holds 3 photos/)).toBeDefined();
  expect(screen.queryByLabelText('Add photos')).toBeNull();

  files.mockResolvedValueOnce().mockRejectedValueOnce(new AppError('offline'));
  expect(await save()).toMatchObject({ kind: 'offline' });
  const refs = await save();
  expect(files).toHaveBeenCalledTimes(3);
  const paths = files.mock.calls.map((c) => c[1]);
  expect(refs).toEqual([path, paths[0], paths[2]]);
  expect(paths[0]).toMatch(/^couples\/c\/timeline\/m_\d{16}_1\.jpg$/);
});

test('a file that is no picture is refused by name of what works; locked, none can be added', async () => {
  const key = await newKey();
  vi.mocked(prepareImage).mockRejectedValue(new AppError('invalid'));
  const { unmount } = show(<Editing stored={[]} />, { photoKeys: { load: async () => key } });
  await screen.findByLabelText('Add photos');
  pick('notes.txt');
  expect(await screen.findByText(/Choose a JPEG, PNG or WebP/)).toBeDefined();
  unmount();
  show(<Editing stored={[]} />, {});
  expect(await screen.findByText(/Photos are locked/)).toBeDefined();
  expect(screen.queryByLabelText('Add photos')).toBeNull();
});

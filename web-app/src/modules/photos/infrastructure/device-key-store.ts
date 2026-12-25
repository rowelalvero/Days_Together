import { deviceDatabase } from '@/core/session/start-over';
import type { KeyOwner, PhotoKeyStore } from '../domain/photo';

const store = 'photo-key';
type Saved = KeyOwner & { key: CryptoKey };

/** One key, in IndexedDB: the only browser storage that keeps a key without making it readable. */
export class DeviceKeyStore implements PhotoKeyStore {
  async load({ userId, coupleId }: KeyOwner): Promise<CryptoKey | null> {
    const saved = await this.run<Saved | undefined>('readonly', (s) => s.get(0));
    return saved?.userId === userId && saved.coupleId === coupleId ? saved.key : null;
  }

  async save(owner: KeyOwner, key: CryptoKey): Promise<void> {
    await this.run('readwrite', (s) => s.put({ ...owner, key } satisfies Saved, 0));
  }

  private async run<T>(mode: IDBTransactionMode, act: (store: IDBObjectStore) => IDBRequest): Promise<T> {
    const opening = indexedDB.open(deviceDatabase);
    opening.onupgradeneeded = () => opening.result.createObjectStore(store);
    const database = await result<IDBDatabase>(opening);
    try {
      return await result<T>(act(database.transaction(store, mode).objectStore(store)));
    } finally {
      // An open connection would hold up deleting it at sign-out.
      database.close();
    }
  }
}

const result = <T>(request: IDBRequest) =>
  new Promise<T>((resolve, reject) => {
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });

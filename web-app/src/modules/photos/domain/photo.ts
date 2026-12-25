import type { SealedKey } from './encryption';

export type PhotoBucket = 'avatars' | 'timeline';

/** Encrypted photo files. Only the uploader can replace or delete one. */
export interface PhotoStore {
  download(bucket: PhotoBucket, path: string): Promise<Uint8Array<ArrayBuffer>>;
  upload(bucket: PhotoBucket, path: string, encrypted: Uint8Array<ArrayBuffer>): Promise<void>;
}

/**
 * The couple's photo key. The web only ever opens the existing one with the
 * recovery code; it never creates, publishes or replaces a key.
 */
export interface PhotoKeyBackupSource {
  /** The sealed backup, or null when the phone hasn't made one for the current code. */
  getSealedBackup(): Promise<string | null>;
}

export interface PhotoKeyOpener {
  /** Null when the code doesn't open this backup. The key can be used but not read. */
  open(sealed: SealedKey): Promise<CryptoKey | null>;
}

/** Keeps the opened key on this device for one user and couple, until the session ends. */
export interface PhotoKeyStore {
  load(owner: KeyOwner): Promise<CryptoKey | null>;
  save(owner: KeyOwner, key: CryptoKey): Promise<void>;
}

export interface KeyOwner {
  userId: string;
  coupleId: string;
}

/**
 * The path in the bucket, or null when this isn't one of the couple's stored
 * photos: old rows hold whole URLs, a file on the phone, or a Google picture.
 */
export function storedPath(bucket: PhotoBucket, ref: string): string | null {
  const value = ref.trim().split('?')[0]!;
  const inUrl = new RegExp(`^https?://[^/]+/storage/v1/object/(?:public|sign|authenticated)/${bucket}/(.+)$`).exec(value)?.[1];
  const path = inUrl ? decodeURIComponent(inUrl) : value.replace(/^\/+/, '').replace(new RegExp(`^${bucket}/`), '');
  return path.startsWith('couples/') ? path : null;
}

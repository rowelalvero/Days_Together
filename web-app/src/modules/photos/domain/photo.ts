export type PhotoBucket = 'avatars' | 'love-notes' | 'timeline';

/** Encrypted photo files. Only the uploader can replace or delete one. */
export interface PhotoStore {
  download(bucket: PhotoBucket, path: string): Promise<Uint8Array>;
  upload(bucket: PhotoBucket, path: string, encrypted: Uint8Array): Promise<void>;
  remove(bucket: PhotoBucket, paths: string[]): Promise<void>;
}

/**
 * The couple's photo key. The web only ever opens the existing one with the
 * recovery code; it never creates, publishes or replaces a key.
 */
export interface PhotoKeyBackupSource {
  /** The sealed backup, or null when the phone hasn't made one. */
  getSealedBackup(): Promise<string | null>;
}

import { decryptPhoto, encryptPhoto } from '../domain/encryption';
import type { KeyOwner, PhotoBucket, PhotoKeyBackupSource, PhotoKeyOpener, PhotoKeyStore, PhotoStore } from '../domain/photo';

export type UnlockResult = CryptoKey | 'no-backup' | 'wrong-code';

/** Everything between an encrypted file and a picture on screen. */
export class PhotoVault {
  constructor(
    private readonly files: PhotoStore,
    private readonly backups: PhotoKeyBackupSource,
    private readonly opener: PhotoKeyOpener,
    private readonly keys: PhotoKeyStore,
  ) {}

  /** The key this device already has, if any. */
  savedKey(owner: KeyOwner): Promise<CryptoKey | null> {
    return this.keys.load(owner);
  }

  async unlock(owner: KeyOwner, recoveryCode: string): Promise<UnlockResult> {
    const backup = await this.backups.getSealedBackup();
    if (!backup) return 'no-backup';
    const key = await this.opener.open({ backup, recoveryCode, coupleId: owner.coupleId });
    if (!key) return 'wrong-code';
    // Without storage it still works, until the page is loaded again.
    await this.keys.save(owner, key).catch(() => {});
    return key;
  }

  async open(key: CryptoKey, bucket: PhotoBucket, path: string): Promise<Blob> {
    const photo = await decryptPhoto(key, await this.files.download(bucket, path));
    // As an image and nothing else, whatever the bytes say they are.
    return new Blob([photo], { type: 'image/jpeg' });
  }

  async add(key: CryptoKey, bucket: PhotoBucket, path: string, photo: Blob): Promise<void> {
    await this.files.upload(bucket, path, await encryptPhoto(key, new Uint8Array(await photo.arrayBuffer())));
  }
}

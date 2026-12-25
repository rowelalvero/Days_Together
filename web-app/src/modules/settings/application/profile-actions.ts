import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { PhotoVault } from '@/modules/photos';
import type { SettingsRepository } from '../domain/settings';

export class ProfileActions {
  constructor(
    private readonly settings: SettingsRepository,
    private readonly photos: Pick<PhotoVault, 'add'>,
    private readonly notices: PartnerNotifier,
  ) {}

  /** Uploads it under a new path, so no device keeps showing the old one. */
  async setPhoto({ userId, coupleId }: { userId: string; coupleId: string }, key: CryptoKey, picture: Blob): Promise<void> {
    const avatarRef = `couples/${coupleId}/avatars/${userId}_${Date.now()}.jpg`;
    await this.photos.add(key, 'avatars', avatarRef, picture);
    await this.settings.updateProfile(userId, { avatarRef });
    void this.notices.notify('profilePhotoUpdated');
  }
}

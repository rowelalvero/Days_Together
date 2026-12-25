/** What the web edits. The phone keeps the rest of the profile. */
export interface ProfileChanges {
  name?: string;
  avatarRef?: string;
}

/** The phone's switches for what the partner's actions notify about, in its order. */
export const notificationFeatures = [
  'chat', 'bucket_list', 'love_meter', 'daily_prompt', 'doodle_notes', 'timeline',
  'time_capsule', 'calendar', 'love_notes', 'gifts', 'relationship', 'memories',
] as const;
export type NotificationFeature = (typeof notificationFeatures)[number];

export interface NotificationPreferences {
  muteAll: boolean;
  quietHours: boolean;
  /** `HH:mm` in `timezone`. */
  quietStart: string;
  quietEnd: string;
  /** Kept by the phone. */
  timezone: string;
  features: Record<NotificationFeature, boolean>;
}

export type PreferenceChanges = Partial<Omit<NotificationPreferences, 'timezone' | 'features'>> & {
  features?: Partial<NotificationPreferences['features']>;
};

export interface SettingsRepository {
  updateProfile(userId: string, changes: ProfileChanges): Promise<void>;
  getNotificationPreferences(userId: string): Promise<NotificationPreferences>;
  /** Writes only what is given, so two devices don't undo each other. */
  changeNotificationPreferences(userId: string, changes: PreferenceChanges): Promise<void>;
}

/** What the web edits. The phone keeps the rest of the profile. */
export interface ProfileChanges {
  name?: string;
  avatarRef?: string;
}

export interface NotificationPreferences {
  muteAll: boolean;
  quietHours: { enabled: boolean; start: string; end: string };
  /** IANA zone the quiet hours are in. */
  timezone: string;
  features: Record<NotificationFeature, boolean>;
}

export type NotificationFeature =
  | 'chat' | 'bucket_list' | 'love_meter' | 'daily_prompt' | 'doodle_notes' | 'timeline'
  | 'time_capsule' | 'calendar' | 'love_notes' | 'gifts' | 'relationship' | 'memories';

export interface SettingsRepository {
  updateProfile(userId: string, changes: ProfileChanges): Promise<void>;
  getNotificationPreferences(userId: string): Promise<NotificationPreferences | null>;
  saveNotificationPreferences(userId: string, preferences: NotificationPreferences): Promise<void>;
}

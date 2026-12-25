import type { SupabaseClient } from '@supabase/supabase-js';
import { requireChanged, unwrap } from '@/core/supabase/result';
import { z } from '@/core/validation';
import {
  notificationFeatures,
  type NotificationFeature,
  type NotificationPreferences,
  type PreferenceChanges,
  type ProfileChanges,
  type SettingsRepository,
} from '../domain/settings';

const column = (feature: NotificationFeature) => `${feature}_enabled` as const;
const row = z.object({
  mute_all: z.boolean(),
  quiet_hours_enabled: z.boolean(),
  quiet_hours_start: z.string(),
  quiet_hours_end: z.string(),
  timezone: z.string(),
  ...(Object.fromEntries(notificationFeatures.map((f) => [column(f), z.boolean()])) as Record<ReturnType<typeof column>, z.ZodBoolean>),
});
const table = 'user_notification_preferences';

export class SupabaseSettingsRepository implements SettingsRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async updateProfile(userId: string, { name, avatarRef }: ProfileChanges): Promise<void> {
    requireChanged(await this.supabase.from('users').update({ display_name: name, avatar_url: avatarRef }).eq('id', userId).select('id'));
  }

  async getNotificationPreferences(userId: string): Promise<NotificationPreferences> {
    // The server makes the row with the account.
    const r = row.parse(unwrap(await this.supabase.from(table).select(Object.keys(row.shape).join(', ')).eq('user_id', userId).single()));
    return {
      muteAll: r.mute_all,
      quietHours: r.quiet_hours_enabled,
      quietStart: r.quiet_hours_start,
      quietEnd: r.quiet_hours_end,
      timezone: r.timezone,
      features: Object.fromEntries(notificationFeatures.map((f) => [f, r[column(f)]])) as NotificationPreferences['features'],
    };
  }

  async changeNotificationPreferences(userId: string, { muteAll, quietHours, quietStart, quietEnd, features = {} }: PreferenceChanges): Promise<void> {
    const changes = {
      mute_all: muteAll,
      quiet_hours_enabled: quietHours,
      quiet_hours_start: quietStart,
      quiet_hours_end: quietEnd,
      ...Object.fromEntries(Object.entries(features).map(([f, on]) => [column(f as NotificationFeature), on])),
    };
    requireChanged(await this.supabase.from(table).update(changes).eq('user_id', userId).select('user_id'));
  }
}

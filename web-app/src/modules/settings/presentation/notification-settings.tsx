'use client';

import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { useContainer } from '@/core/di/container-provider';
import { errorMessage } from '@/core/errors/error-message';
import { QueryStatus } from '@/shared/components/query-status';
import { TextField } from '@/shared/components/ui/field';
import { SwitchRow } from '@/shared/components/ui/switch';
import { notificationFeatures, type NotificationFeature, type NotificationPreferences, type PreferenceChanges } from '../domain/settings';

const names: Record<NotificationFeature, [string, string]> = {
  chat: ['Chat', 'New messages'],
  bucket_list: ['Bucket list', 'Items added, changed or done'],
  love_meter: ['Love meter', 'Moods your partner shares'],
  daily_prompt: ['Daily question', 'When your partner answers'],
  doodle_notes: ['Scrapbook', 'New drawings'],
  timeline: ['Memories', 'New memories and notes on them'],
  time_capsule: ['Time capsules', 'Locked and opened ones'],
  calendar: ['Calendar', 'Events added, changed or removed'],
  love_notes: ['Love notes', 'New written and photo notes'],
  gifts: ['Gifts', 'Gift ideas and reminders'],
  relationship: ['Relationship', 'Profile changes'],
  memories: ['Shared album', 'Album updates'],
};

export function NotificationSettings({ userId }: { userId: string }) {
  const { settings } = useContainer();
  const queries = useQueryClient();
  const queryKey = ['notification-preferences', userId];
  const { data: saved, error, refetch } = useQuery({ queryKey, queryFn: () => settings.getNotificationPreferences(userId) });
  const show = ({ features, ...rest }: PreferenceChanges) =>
    queries.setQueryData<NotificationPreferences>(queryKey, (now) => now && { ...now, ...rest, features: { ...now.features, ...features } });
  // Shown at once, saved in order, and only that change put back if the server refuses.
  const { mutate: change } = useMutation({
    scope: { id: 'notification-preferences' },
    mutationFn: (changes: PreferenceChanges) => settings.changeNotificationPreferences(userId, changes),
    onMutate: async (changes) => {
      await queries.cancelQueries({ queryKey });
      const before = queries.getQueryData<NotificationPreferences>(queryKey);
      show(changes);
      return before;
    },
    onError: (error, { features = {}, ...rest }, before) => {
      if (before) {
        const old = <T extends object>(from: T, keys: object) => Object.fromEntries(Object.entries(from).filter(([key]) => key in keys)) as Partial<T>;
        show({ ...old(before, rest), features: old(before.features, features) });
      }
      toast.error(errorMessage(error));
    },
  });
  if (!saved) return <QueryStatus what="your notification settings" error={error} retry={refetch} />;

  return (
    <div className="grid max-w-prose gap-10">
      <section aria-label="All notifications" className="border-t">
        <SwitchRow label="Mute everything" checked={saved.muteAll} onChange={(muteAll) => change({ muteAll })} />
        <SwitchRow
          label="Quiet hours"
          hint={`No notifications between these times, in your phone’s time zone (${saved.timezone.replaceAll('_', ' ')}).`}
          checked={saved.quietHours}
          disabled={saved.muteAll}
          onChange={(quietHours) => change({ quietHours })}
        />
        {saved.quietHours && !saved.muteAll && (
          <div className="grid grid-cols-2 gap-4 border-b py-4">
            <Time label="From" value={saved.quietStart} onSave={(quietStart) => change({ quietStart })} />
            <Time label="Until" value={saved.quietEnd} onSave={(quietEnd) => change({ quietEnd })} />
          </div>
        )}
      </section>
      <section aria-labelledby="features">
        <h2 id="features" className="border-b pb-2 font-medium text-muted-foreground">
          Notify me about
        </h2>
        {notificationFeatures.map((feature) => {
          const [label, hint] = names[feature];
          return (
            <SwitchRow
              key={feature}
              label={label}
              hint={hint}
              checked={saved.features[feature]}
              disabled={saved.muteAll}
              onChange={(on) => change({ features: { [feature]: on } })}
            />
          );
        })}
      </section>
    </div>
  );
}

/** Saves on leaving the field: typing a time passes through others. */
function Time({ label, value, onSave }: { label: string; value: string; onSave: (value: string) => void }) {
  return (
    <TextField
      key={value}
      label={label}
      type="time"
      defaultValue={value}
      onBlur={(e) => {
        if (!e.target.value) e.target.value = value;
        else if (e.target.value !== value) onSave(e.target.value);
      }}
    />
  );
}

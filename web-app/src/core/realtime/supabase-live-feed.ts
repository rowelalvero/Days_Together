import type { RealtimeChannel, SupabaseClient } from '@supabase/supabase-js';
import { coupleTables, type LiveFeed, type LiveListener, type LiveTable, type Viewer } from './live-feed';

/** The phone joins the same one, and the server admits only the couple to it. */
export const presenceTopic = (coupleId: string) => `couple_presence_${coupleId}`;

export class SupabaseLiveFeed implements LiveFeed {
  constructor(private readonly supabase: SupabaseClient) {}

  follow({ userId, coupleId }: Viewer, { onLive, onChange }: LiveListener): () => void {
    const prepare = () => {
      const channel = this.supabase.channel(`web:${coupleId}`);
      const listen = (table: LiveTable, filter: string) =>
        channel.on('postgres_changes', { event: '*', schema: 'public', table, filter }, (change) => onChange(table, change.new));
      for (const table of coupleTables) listen(table, `couple_id=eq.${coupleId}`);
      listen('couples', `id=eq.${coupleId}`);
      // Leaving the couple clears couple_id, which the filter above no longer matches.
      listen('users', `id=eq.${userId}`);
      // This, not SUBSCRIBED, says changes are arriving: it comes seconds later.
      return channel.on('system', {}, (event) => {
        if (event.extension === 'postgres_changes') onLive(event.status === 'ok');
      });
    };
    return this.open(prepare, (isJoined) => {
      if (!isJoined) onLive(false);
    });
  }

  meet({ userId, coupleId }: Viewer, onPresent: (userIds: ReadonlySet<string>) => void): () => void {
    const prepare = () => {
      const channel = this.supabase.channel(presenceTopic(coupleId), { config: { private: true } });
      return channel.on('presence', { event: 'sync' }, () =>
        onPresent(new Set(Object.values(channel.presenceState<{ user_id: string }>()).flatMap((seen) => seen.map((p) => p.user_id)))),
      );
    };
    let joined: RealtimeChannel | null = null;
    const show = () => {
      void (document.hidden ? joined?.untrack() : joined?.track({ user_id: userId, online_at: new Date().toISOString() }));
    };
    document.addEventListener('visibilitychange', show);
    const leave = this.open(prepare, (isJoined, channel) => {
      joined = isJoined ? channel : null;
      if (isJoined) show();
      else onPresent(new Set());
    });
    return () => {
      document.removeEventListener('visibilitychange', show);
      leave();
    };
  }

  private open(prepare: () => RealtimeChannel, onStatus: (isJoined: boolean, channel: RealtimeChannel) => void): () => void {
    let left = false;
    let channel: RealtimeChannel | undefined;
    let again: ReturnType<typeof setTimeout> | undefined;
    const join = () => {
      if (left) return;
      const joining = (channel = prepare());
      joining.subscribe((status) => {
        if (left) return;
        onStatus(status === 'SUBSCRIBED', joining);
        // The client rejoins after an error by itself, but not when the server
        // closes a channel, as it does when a tab sleeps past its token's end.
        if (status === 'CLOSED') again = setTimeout(start, 5_000);
      });
    };
    // Joining before the token is known would join as nobody. This also renews an expired one.
    const start = () => void this.supabase.realtime.setAuth().then(join, join);
    start();
    return () => {
      left = true;
      clearTimeout(again);
      if (channel) void this.supabase.removeChannel(channel);
    };
  }
}

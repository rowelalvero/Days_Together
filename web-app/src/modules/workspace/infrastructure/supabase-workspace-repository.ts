import type { SupabaseClient } from '@supabase/supabase-js';
import { z } from '@/core/validation';
import { wallClockFromDb } from '@/core/dates/wall-clock';
import { toAppError } from '@/core/errors/app-error';
import type { Workspace, WorkspaceRepository } from '../domain/workspace';

const memberRow = z
  .object({ id: z.string(), display_name: z.string().nullable(), avatar_url: z.string().nullable() })
  .transform((r) => ({ id: r.id, name: r.display_name, avatarRef: r.avatar_url }));

const membershipRow = z.object({ couple_id: z.string().nullable(), onboarded_couple_id: z.string().nullable() });

const coupleRow = z.object({
  id: z.string(),
  status: z.enum(['waiting', 'active', 'disconnected', 'archived']),
  story_title: z.string().nullable(),
  start_date: z.string().nullable(),
  start_time_hour: z.number().nullable(),
  start_time_minute: z.number().nullable(),
});

export class SupabaseWorkspaceRepository implements WorkspaceRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async getMine(userId: string): Promise<Workspace | null> {
    const mine = await this.supabase.from('users').select('couple_id, onboarded_couple_id').eq('id', userId).maybeSingle();
    if (mine.error) throw toAppError(mine.error, mine.status);
    const membership = membershipRow.nullable().parse(mine.data);
    const coupleId = membership?.couple_id;
    if (!coupleId) return null;

    // Columns are named: `*` would also fetch recovery_code_hash (audit S-04).
    const [couple, members] = await Promise.all([
      this.supabase
        .from('couples')
        .select('id, status, story_title, start_date, start_time_hour, start_time_minute')
        .eq('id', coupleId)
        .single(),
      this.supabase.from('users').select('id, display_name, avatar_url').eq('couple_id', coupleId),
    ]);
    if (couple.error) throw toAppError(couple.error, couple.status);
    if (members.error) throw toAppError(members.error, members.status);

    const row = coupleRow.parse(couple.data);
    const people = z.array(memberRow).parse(members.data);
    const me = people.find((p) => p.id === userId);
    // The user left between the two reads.
    if (!me) return null;

    return {
      id: row.id,
      status: row.status,
      title: row.story_title,
      startDate: row.start_date && {
        date: wallClockFromDb(row.start_date).date,
        hour: row.start_time_hour ?? 0,
        minute: row.start_time_minute ?? 0,
      } || null,
      isSetUp: membership.onboarded_couple_id === coupleId,
      me,
      partner: people.find((p) => p.id !== userId) ?? null,
    };
  }
}

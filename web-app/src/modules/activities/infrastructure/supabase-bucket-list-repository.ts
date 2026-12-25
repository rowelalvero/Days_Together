import type { SupabaseClient } from '@supabase/supabase-js';
import { wallClockFromDb, wallClockToDb, type WallClock } from '@/core/dates/wall-clock';
import { requireChanged, unwrap } from '@/core/supabase/result';
import { z } from '@/core/validation';
import type { BucketItem, BucketListRepository, NewBucketItem } from '../domain/activity';

const wallClock = z.string().nullable().transform((v) => (v ? wallClockFromDb(v) : null));
const row = z
  .object({
    id: z.string(),
    title: z.string(),
    is_completed: z.boolean().nullable(),
    completed_at: wallClock,
    scheduled_at: wallClock,
    order_index: z.number().nullable(),
    created_by: z.string().nullable(),
  })
  .transform((r): BucketItem => ({
    id: r.id,
    title: r.title,
    isCompleted: r.is_completed ?? false,
    completedAt: r.completed_at,
    scheduledAt: r.scheduled_at,
    order: r.order_index ?? 0,
    createdBy: r.created_by,
  }));

const toDb = (at: WallClock | null) => at && wallClockToDb(at);

export class SupabaseBucketListRepository implements BucketListRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  private get table() {
    return this.supabase.from('bucket_list');
  }

  async list(coupleId: string): Promise<BucketItem[]> {
    const result = await this.table
      .select('id, title, is_completed, completed_at, scheduled_at, order_index, created_by')
      .eq('couple_id', coupleId)
      .order('order_index')
      // Two items can share a number; the list must not reshuffle between reads.
      .order('id');
    return z.array(row).parse(unwrap(result));
  }

  async create(coupleId: string, { id, title, scheduledAt, order }: NewBucketItem): Promise<void> {
    unwrap(await this.table.upsert({ id, couple_id: coupleId, title, scheduled_at: toDb(scheduledAt), order_index: order }));
  }

  async update(id: string, { title, scheduledAt }: Partial<Pick<BucketItem, 'title' | 'scheduledAt'>>): Promise<void> {
    await this.write(id, { title, scheduled_at: scheduledAt === undefined ? undefined : toDb(scheduledAt) });
  }

  setCompleted(id: string, completedAt: WallClock | null): Promise<void> {
    return this.write(id, { is_completed: completedAt !== null, completed_at: toDb(completedAt) });
  }

  setOrder(id: string, order: number): Promise<void> {
    return this.write(id, { order_index: order });
  }

  async delete(id: string): Promise<void> {
    requireChanged(await this.table.delete().eq('id', id).select('id'));
  }

  private async write(id: string, changes: Record<string, unknown>): Promise<void> {
    requireChanged(await this.table.update(changes).eq('id', id).select('id'));
  }
}

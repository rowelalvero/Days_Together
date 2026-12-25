import type { SupabaseClient } from '@supabase/supabase-js';
import { requireChanged, unwrap, unwrapRpc } from '@/core/supabase/result';
import { z } from '@/core/validation';
import type { DeletionRequest, DeletionRequestRepository, DeletionTarget } from '../domain/deletion-request';

const row = z
  .object({
    id: z.string(),
    target_table: z.enum(['timeline_items', 'bucket_list', 'calendar_events', 'time_capsules', 'topic_cards']),
    target_id: z.string(),
    item_label: z.string(),
    requested_by: z.string(),
    author_id: z.string(),
    status: z.enum(['pending', 'declined']),
    created_at: z.string(),
  })
  .transform((r): DeletionRequest => ({
    id: r.id,
    target: { table: r.target_table, id: r.target_id },
    itemLabel: r.item_label,
    requestedBy: r.requested_by,
    authorId: r.author_id,
    status: r.status,
    createdAt: new Date(r.created_at),
  }));

export class SupabaseDeletionRequestRepository implements DeletionRequestRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async list(coupleId: string): Promise<DeletionRequest[]> {
    const result = await this.supabase
      .from('deletion_requests')
      .select('id, target_table, target_id, item_label, requested_by, author_id, status, created_at')
      .eq('couple_id', coupleId)
      .order('created_at', { ascending: false });
    return z.array(row).parse(unwrap(result));
  }

  async request(table: DeletionTarget, itemId: string): Promise<{ alreadyPending: boolean }> {
    const answer = unwrapRpc(await this.supabase.rpc('request_deletion', { p_table: table, p_id: itemId }));
    return { alreadyPending: z.object({ already_pending: z.boolean() }).parse(answer).already_pending };
  }

  async resolve(requestId: string, approve: boolean): Promise<void> {
    unwrapRpc(await this.supabase.rpc('resolve_deletion_request', { p_request_id: requestId, p_approve: approve }));
  }

  async withdraw(requestId: string): Promise<void> {
    requireChanged(await this.supabase.from('deletion_requests').delete().eq('id', requestId).select('id'));
  }
}

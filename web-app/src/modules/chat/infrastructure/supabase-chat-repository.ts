import type { SupabaseClient } from '@supabase/supabase-js';
import { requireChanged, unwrap } from '@/core/supabase/result';
import { z } from '@/core/validation';
import type { ChatCursor, ChatMessage, ChatPage, ChatRepository, OutgoingMessage } from '../domain/chat';

const row = z.object({ id: z.string(), sender_id: z.string().nullable(), content: z.string().nullable(), created_at: z.string() });
const columns = 'id, sender_id, content, created_at';
const toMessage = (r: z.infer<typeof row>): ChatMessage => ({
  id: r.id,
  senderId: r.sender_id,
  content: r.content ?? '',
  createdAt: new Date(r.created_at),
});

/** The table also holds scrapbook notes; the chat is the rows of type `chat`. */
export class SupabaseChatRepository implements ChatRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  private get table() {
    return this.supabase.from('love_notes');
  }

  async list(coupleId: string, { before, limit }: { before?: ChatCursor; limit: number }): Promise<ChatPage> {
    let query = this.table.select(columns).eq('couple_id', coupleId).eq('type', 'chat');
    if (before) query = query.or(`created_at.lt."${before.createdAt}",and(created_at.eq."${before.createdAt}",id.lt.${before.id})`);
    const result = await query.order('created_at', { ascending: false }).order('id', { ascending: false }).limit(limit);
    const rows = z.array(row).parse(unwrap(result));
    const last = rows.at(-1);
    return { messages: rows.map(toMessage), next: last && rows.length === limit ? { createdAt: last.created_at, id: last.id } : null };
  }

  async send(coupleId: string, { id, senderId, content }: OutgoingMessage): Promise<ChatMessage> {
    const result = await this.table
      .upsert({ id, couple_id: coupleId, type: 'chat', content, sender_id: senderId })
      .select(columns)
      .single();
    return toMessage(row.parse(unwrap(result)));
  }

  async delete(id: string): Promise<void> {
    requireChanged(await this.table.delete().eq('id', id).select('id'));
  }
}

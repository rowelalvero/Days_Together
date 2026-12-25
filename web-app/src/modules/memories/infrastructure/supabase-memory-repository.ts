import type { SupabaseClient } from '@supabase/supabase-js';
import { toLocalIso } from '@/core/dates/instant';
import { AppError } from '@/core/errors/app-error';
import { requireChanged, unwrap, unwrapRpc } from '@/core/supabase/result';
import { z } from '@/core/validation';
import type { Memory, MemoryComment, MemoryContent, MemoryCursor, MemoryPage, MemoryRepository, NewComment } from '../domain/memory';

const columns = 'id, title, description, location, date, mood, photo_urls, network_image_url, is_pinned, created_by, comments, version';

const comment = z
  .object({
    id: z.string(),
    authorId: z.string().nullish(),
    authorName: z.string().nullish(),
    content: z.string().nullish(),
    // The phone writes this one on its own clock, with no offset.
    date: z.string().transform((v) => new Date(v)).refine((d) => !Number.isNaN(d.getTime())),
    isPinned: z.boolean().nullish(),
  })
  .transform((c): MemoryComment => ({
    id: c.id,
    authorId: c.authorId ?? null,
    authorName: c.authorName || 'Someone',
    content: c.content ?? '',
    date: c.date,
    isPinned: c.isPinned ?? false,
  }));

/** Free-form JSON on old rows, sometimes as text: one bad note must not hide the memory. */
function readComments(value: unknown): MemoryComment[] {
  let list = value;
  if (typeof list === 'string') {
    try {
      list = JSON.parse(list);
    } catch {
      return [];
    }
  }
  return Array.isArray(list) ? list.flatMap((c) => comment.safeParse(c).data ?? []) : [];
}

const memoryRow = z
  .object({
    id: z.string(),
    title: z.string(),
    description: z.string().nullable(),
    location: z.string().nullable(),
    date: z.string(),
    mood: z.string().nullable(),
    photo_urls: z.array(z.string()).nullable(),
    network_image_url: z.string().nullable(),
    is_pinned: z.boolean().nullable(),
    created_by: z.string().nullable(),
    comments: z.unknown(),
    version: z.number(),
  })
  .transform((r): Memory => ({
    id: r.id,
    title: r.title,
    description: r.description ?? '',
    location: r.location || null,
    date: new Date(r.date),
    mood: r.mood ?? '😍',
    // Memories from before multi-photo have only the cover column.
    photoRefs: r.photo_urls?.length ? r.photo_urls : r.network_image_url ? [r.network_image_url] : [],
    isPinned: r.is_pinned ?? false,
    createdBy: r.created_by,
    comments: readComments(r.comments),
    version: r.version,
  }));

const table = 'timeline_items';

export class SupabaseMemoryRepository implements MemoryRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async list(coupleId: string, { after, limit, withPhotos }: { after?: MemoryCursor; limit: number; withPhotos?: boolean }): Promise<MemoryPage> {
    let query = this.supabase.from(table).select(columns).eq('couple_id', coupleId);
    // The cover's column, set whenever there is any photo.
    if (withPhotos) query = query.neq('network_image_url', '');
    if (after) query = query.or(`date.lt."${after.date}",and(date.eq."${after.date}",id.lt.${after.id})`);
    const rows = z
      .array(z.looseObject({ id: z.string(), date: z.string() }))
      .parse(unwrap(await query.order('date', { ascending: false }).order('id', { ascending: false }).limit(limit)));
    const last = rows.at(-1);
    return {
      memories: z.array(memoryRow).parse(rows),
      next: last && rows.length === limit ? { date: last.date, id: last.id } : null,
    };
  }

  async listBetween(coupleId: string, from: Date, to: Date): Promise<Memory[]> {
    const result = await this.supabase
      .from(table)
      .select(columns)
      .eq('couple_id', coupleId)
      .gte('date', from.toISOString())
      .lt('date', to.toISOString())
      .order('date')
      .order('id');
    return z.array(memoryRow).parse(unwrap(result));
  }

  async get(id: string): Promise<Memory | null> {
    return memoryRow.nullable().parse(unwrap(await this.supabase.from(table).select(columns).eq('id', id).maybeSingle()));
  }

  async create(coupleId: string, { id, ...content }: MemoryContent & { id: string }): Promise<void> {
    // An upsert, so sending it again after a lost answer is harmless.
    unwrap(
      await this.supabase.from(table).upsert({
        id,
        couple_id: coupleId,
        title: content.title,
        description: content.description,
        location: content.location,
        date: content.date.toISOString(),
        mood: content.mood,
        network_image_url: content.photoRefs[0] ?? null,
        photo_urls: content.photoRefs,
        is_image_card: content.photoRefs.length > 0,
      }),
    );
  }

  async update(id: string, expectedVersion: number, content: MemoryContent): Promise<void> {
    // Two columns only the phone uses. The RPC writes every column, so they are
    // read first; if they change meanwhile, the version check refuses.
    const cover = content.photoRefs[0] ?? null;
    const kept = z
      .object({ image_path: z.string().nullable(), is_image_card: z.boolean().nullable(), network_image_url: z.string().nullable() })
      .nullable()
      .parse(unwrap(await this.supabase.from(table).select('image_path, is_image_card, network_image_url').eq('id', id).maybeSingle()));
    if (!kept) throw new AppError('not-found');
    unwrapRpc(
      await this.supabase.rpc('update_timeline_item', {
        p_id: id,
        p_expected_version: expectedVersion,
        p_title: content.title,
        p_description: content.description,
        p_location: content.location,
        p_date: content.date.toISOString(),
        p_mood: content.mood,
        // The phone's own copy of the cover, while it still is the cover.
        p_image_path: cover === kept.network_image_url ? kept.image_path : null,
        p_network_image_url: cover,
        p_photo_urls: content.photoRefs,
        p_is_image_card: cover ? true : kept.is_image_card,
      }),
    );
  }

  async delete(id: string): Promise<void> {
    const gone = unwrap(await this.supabase.from(table).delete().eq('id', id).select('id')) as unknown[];
    // Nothing deleted: already gone, or not this user's to delete.
    if (gone.length === 0 && (await this.get(id))) throw new AppError('forbidden');
  }

  async setPinned(id: string, pinned: boolean): Promise<void> {
    requireChanged(await this.supabase.from(table).update({ is_pinned: pinned }).eq('id', id).select('id'));
  }

  async addComment(memoryId: string, { id, authorName, content, date }: NewComment): Promise<void> {
    // The server stamps the author.
    const note = { id, authorName, content, date: toLocalIso(date), isPinned: false };
    this.requireFound(await this.supabase.rpc('add_timeline_comment', { p_item_id: memoryId, p_comment: note }));
  }

  async deleteComment(memoryId: string, commentId: string): Promise<void> {
    this.requireFound(await this.supabase.rpc('delete_timeline_comment', { p_item_id: memoryId, p_comment_id: commentId }));
  }

  async toggleCommentPin(memoryId: string, commentId: string): Promise<void> {
    this.requireFound(await this.supabase.rpc('toggle_timeline_comment_pin', { p_item_id: memoryId, p_comment_id: commentId }));
  }

  private requireFound(result: { data: unknown; error: unknown; status: number }): void {
    if (unwrap(result) !== true) throw new AppError('not-found');
  }
}

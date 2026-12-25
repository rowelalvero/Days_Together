import type { SupabaseClient } from '@supabase/supabase-js';
import { addDays, wallClockFromDb, wallClockToDb } from '@/core/dates/wall-clock';
import { requireChanged, unwrap } from '@/core/supabase/result';
import { z } from '@/core/validation';
import { calendarEventTypes, type CalendarEvent, type CalendarEventContent, type CalendarRepository } from '../domain/activity';

const row = z
  .object({
    id: z.string(),
    title: z.string(),
    description: z.string().nullable(),
    date: z.string(),
    hour: z.number().nullable(),
    minute: z.number().nullable(),
    type: z.number().nullable(),
    is_recurring_yearly: z.boolean().nullable(),
    created_by: z.string().nullable(),
  })
  .transform((r): CalendarEvent => ({
    id: r.id,
    title: r.title,
    description: r.description || null,
    date: wallClockFromDb(r.date).date,
    time: r.hour !== null && r.minute !== null ? { hour: r.hour, minute: r.minute } : null,
    type: calendarEventTypes[r.type ?? 4] ?? 'other',
    isRecurringYearly: r.is_recurring_yearly ?? false,
    createdBy: r.created_by,
  }));

const columns = (event: CalendarEventContent) => ({
  title: event.title,
  description: event.description,
  date: wallClockToDb({ date: event.date, hour: 0, minute: 0 }),
  hour: event.time?.hour ?? null,
  minute: event.time?.minute ?? null,
  type: calendarEventTypes.indexOf(event.type),
  is_recurring_yearly: event.isRecurringYearly,
});

export class SupabaseCalendarRepository implements CalendarRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  private get table() {
    return this.supabase.from('calendar_events');
  }

  async list(coupleId: string, { from, to }: { from: string; to: string }): Promise<CalendarEvent[]> {
    const result = await this.table
      .select('id, title, description, date, hour, minute, type, is_recurring_yearly, created_by')
      .eq('couple_id', coupleId)
      .or(`is_recurring_yearly.is.true,and(date.gte.${from},date.lt.${addDays(to, 1)})`)
      .order('hour', { nullsFirst: true })
      .order('minute')
      .order('id');
    return z.array(row).parse(unwrap(result));
  }

  async create(coupleId: string, event: CalendarEventContent): Promise<void> {
    unwrap(await this.table.upsert({ id: event.id, couple_id: coupleId, ...columns(event) }));
  }

  async update(event: CalendarEventContent): Promise<void> {
    requireChanged(await this.table.update(columns(event)).eq('id', event.id).select('id'));
  }

  async delete(id: string): Promise<void> {
    requireChanged(await this.table.delete().eq('id', id).select('id'));
  }
}

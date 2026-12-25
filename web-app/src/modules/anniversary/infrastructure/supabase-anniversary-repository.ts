import type { SupabaseClient } from '@supabase/supabase-js';
import { wallClockToDb, type WallClock } from '@/core/dates/wall-clock';
import { requireChanged } from '@/core/supabase/result';
import type { AnniversaryRepository } from '../domain/anniversary';

export class SupabaseAnniversaryRepository implements AnniversaryRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async setStart(coupleId: string, { date, hour, minute }: WallClock): Promise<void> {
    requireChanged(
      await this.supabase
        .from('couples')
        // The time has its own columns.
        .update({ start_date: wallClockToDb({ date, hour: 0, minute: 0 }), start_time_hour: hour, start_time_minute: minute })
        .eq('id', coupleId)
        .select('id'),
    );
  }
}

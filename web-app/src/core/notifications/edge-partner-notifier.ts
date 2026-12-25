import type { SupabaseClient } from '@supabase/supabase-js';
import { toAppError } from '@/core/errors/app-error';
import type { PartnerNotice, PartnerNotifier } from './partner-notifier';

/** Server only: the push function refuses calls from a page of another origin. Carries the user's own token. */
export class EdgePartnerNotifier implements PartnerNotifier {
  constructor(private readonly supabase: SupabaseClient) {}

  async notify(notice: PartnerNotice, itemId?: string): Promise<void> {
    const { error } = await this.supabase.functions.invoke('send-push-notification', { body: { notice, item_id: itemId } });
    if (error) throw toAppError(error, (error.context as Response | undefined)?.status);
  }
}

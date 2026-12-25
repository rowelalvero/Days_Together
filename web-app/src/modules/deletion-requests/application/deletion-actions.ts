import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { DeletionRequestRepository, DeletionTarget } from '../domain/deletion-request';

export class DeletionActions {
  constructor(
    private readonly requests: DeletionRequestRepository,
    private readonly notices: PartnerNotifier,
  ) {}

  async ask(table: DeletionTarget, itemId: string): Promise<{ alreadyPending: boolean }> {
    const result = await this.requests.request(table, itemId);
    // Without the item, as on the phone.
    if (!result.alreadyPending) void this.notices.notify('deletionRequested');
    return result;
  }

  async answer(requestId: string, approve: boolean): Promise<void> {
    await this.requests.resolve(requestId, approve);
    void this.notices.notify(approve ? 'deletionApproved' : 'deletionDeclined');
  }
}

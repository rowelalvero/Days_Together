import type { WallClock } from '@/core/dates/wall-clock';
import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { BucketItem, BucketListRepository, NewBucketItem } from '../domain/activity';

/** Writes, and the same notices the phone sends for them. */
export class BucketListActions {
  constructor(
    private readonly items: BucketListRepository,
    private readonly notices: PartnerNotifier,
  ) {}

  async add(coupleId: string, item: NewBucketItem): Promise<void> {
    await this.items.create(coupleId, item);
    void this.notices.notify('bucketListAdded', item.id);
  }

  async update(id: string, changes: Partial<Pick<BucketItem, 'title' | 'scheduledAt'>>): Promise<void> {
    await this.items.update(id, changes);
    void this.notices.notify('bucketListUpdated', id);
  }

  async setCompleted(id: string, completedAt: WallClock | null): Promise<void> {
    await this.items.setCompleted(id, completedAt);
    if (completedAt) void this.notices.notify('bucketListCompleted', id);
  }

  /** Numbers the list from 0 in this order, writing only what changed. */
  async reorder(ordered: BucketItem[]): Promise<void> {
    for (const [index, item] of ordered.entries()) {
      if (item.order !== index) await this.items.setOrder(item.id, index);
    }
  }

  async delete(id: string, list: BucketItem[]): Promise<void> {
    await this.items.delete(id);
    void this.notices.notify('bucketListDeleted', id);
    // The phone numbers a new item by the list's length, so leave no gap. The
    // item is gone either way.
    await this.reorder(list.filter((i) => i.id !== id)).catch(() => {});
  }
}

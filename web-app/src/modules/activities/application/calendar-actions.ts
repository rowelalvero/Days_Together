import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { CalendarEventContent, CalendarRepository } from '../domain/activity';

/** Writes, and the same notices the phone sends for them. */
export class CalendarActions {
  constructor(
    private readonly events: CalendarRepository,
    private readonly notices: PartnerNotifier,
  ) {}

  async add(coupleId: string, event: CalendarEventContent): Promise<void> {
    await this.events.create(coupleId, event);
    void this.notices.notify('calendarEventAdded', event.id);
  }

  async update(event: CalendarEventContent): Promise<void> {
    await this.events.update(event);
    void this.notices.notify('calendarEventUpdated', event.id);
  }

  async delete(id: string): Promise<void> {
    await this.events.delete(id);
    void this.notices.notify('calendarEventDeleted', id);
  }
}

import type { WallClock } from '@/core/dates/wall-clock';

export interface BucketItem {
  id: string;
  title: string;
  isCompleted: boolean;
  completedAt: WallClock | null;
  /** Midnight means a day with no time, as on the phone. */
  scheduledAt: WallClock | null;
  order: number;
  createdBy: string | null;
}

export type NewBucketItem = Pick<BucketItem, 'id' | 'title' | 'scheduledAt' | 'order'>;

export interface BucketListRepository {
  /** In the couple's own order. */
  list(coupleId: string): Promise<BucketItem[]>;
  /** Safe to repeat with the same id. */
  create(coupleId: string, item: NewBucketItem): Promise<void>;
  /** The title is the author's; the date, completing and ordering are shared. */
  update(id: string, changes: Partial<Pick<BucketItem, 'title' | 'scheduledAt'>>): Promise<void>;
  setCompleted(id: string, completedAt: WallClock | null): Promise<void>;
  setOrder(id: string, order: number): Promise<void>;
  delete(id: string): Promise<void>;
}

/** Stored by position, so the order must match the phone's enum. */
export const calendarEventTypes = ['anniversary', 'birthday', 'date', 'travel', 'other'] as const;
export type CalendarEventType = (typeof calendarEventTypes)[number];

export interface CalendarEvent {
  id: string;
  title: string;
  description: string | null;
  /** `yyyy-MM-dd` */
  date: string;
  time: { hour: number; minute: number } | null;
  type: CalendarEventType;
  /** The phone shows these every year but offers no way to set it, so neither does the web. */
  isRecurringYearly: boolean;
  createdBy: string | null;
}

export type CalendarEventContent = Omit<CalendarEvent, 'createdBy'>;

export const isOn = (event: Pick<CalendarEvent, 'date' | 'isRecurringYearly'>, day: string) =>
  event.isRecurringYearly ? event.date.slice(5) === day.slice(5) : event.date === day;

export interface CalendarRepository {
  /** Events dated in the range (inclusive), plus every yearly one. */
  list(coupleId: string, range: { from: string; to: string }): Promise<CalendarEvent[]>;
  /** Safe to repeat with the same id. */
  create(coupleId: string, event: CalendarEventContent): Promise<void>;
  update(event: CalendarEventContent): Promise<void>;
  delete(id: string): Promise<void>;
}

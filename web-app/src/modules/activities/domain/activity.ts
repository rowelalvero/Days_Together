import type { WallClock } from '@/core/dates/wall-clock';

export interface BucketItem {
  id: string;
  title: string;
  isCompleted: boolean;
  completedAt: WallClock | null;
  scheduledAt: WallClock | null;
  order: number;
  createdBy: string | null;
}

export interface BucketListRepository {
  list(coupleId: string): Promise<BucketItem[]>;
  create(coupleId: string, item: Pick<BucketItem, 'id' | 'title' | 'scheduledAt' | 'order'>): Promise<void>;
  /** The title is the author's; completing and ordering are shared. */
  rename(id: string, title: string): Promise<void>;
  setCompleted(id: string, completedAt: WallClock | null): Promise<void>;
  setOrder(id: string, order: number): Promise<void>;
  delete(id: string): Promise<void>;
}

/** Stored by position, so the order must match the phone's enum. */
export const calendarEventTypes = ['anniversary', 'birthday', 'date', 'travel', 'other'] as const;

export interface CalendarEvent {
  id: string;
  title: string;
  description: string | null;
  /** `yyyy-MM-dd` */
  date: string;
  time: { hour: number; minute: number } | null;
  type: (typeof calendarEventTypes)[number];
  isRecurringYearly: boolean;
  createdBy: string | null;
}

export interface CalendarRepository {
  /** Events dated in the range (inclusive), plus every yearly one. */
  list(coupleId: string, range: { from: string; to: string }): Promise<CalendarEvent[]>;
  create(coupleId: string, event: Omit<CalendarEvent, 'createdBy'>): Promise<void>;
  update(event: Omit<CalendarEvent, 'createdBy'>): Promise<void>;
  delete(id: string): Promise<void>;
}

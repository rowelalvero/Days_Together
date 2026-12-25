import type { WallClock } from '@/core/dates/wall-clock';

/** The start date is read as part of the workspace; milestones are computed from it. */
export interface AnniversaryRepository {
  setStart(coupleId: string, start: WallClock): Promise<void>;
}

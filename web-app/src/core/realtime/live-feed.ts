/** Tables of couple rows whose changes the pages show. */
export const coupleTables = ['timeline_items', 'bucket_list', 'calendar_events', 'love_notes', 'daily_questions', 'deletion_requests', 'users'] as const;
export type LiveTable = (typeof coupleTables)[number] | 'couples';

export interface Viewer {
  userId: string;
  coupleId: string;
}

export interface LiveListener {
  /**
   * True each time changes start to arrive, also after a lost connection.
   * Whatever changed before that was never sent, so load again now.
   */
  onLive(isLive: boolean): void;
  /** `row` is empty for a delete. */
  onChange(table: LiveTable, row: Record<string, unknown>): void;
}

/** Changes as they happen. Each function returns the one that stops it. */
export interface LiveFeed {
  follow(viewer: Viewer, listener: LiveListener): () => void;
  /** Shows this user as online while the page is in view, and tells who else in the couple is. */
  meet(viewer: Viewer, onPresent: (userIds: ReadonlySet<string>) => void): () => void;
}

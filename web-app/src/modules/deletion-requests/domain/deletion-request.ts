export type DeletionTarget = 'timeline_items' | 'bucket_list' | 'calendar_events' | 'time_capsules' | 'topic_cards';

/** One partner asking the author to delete the author's item. */
export interface DeletionRequest {
  id: string;
  target: { table: DeletionTarget; id: string };
  itemLabel: string;
  requestedBy: string;
  authorId: string;
  /** Approving deletes the item and the request with it. */
  status: 'pending' | 'declined';
  createdAt: Date;
}

/** The server enforces who may ask and who may answer. */
export interface DeletionRequestRepository {
  /** Newest first. */
  list(coupleId: string): Promise<DeletionRequest[]>;
  request(table: DeletionTarget, itemId: string): Promise<{ alreadyPending: boolean }>;
  resolve(requestId: string, approve: boolean): Promise<void>;
  /** The asker takes back a pending request or dismisses a declined one. */
  withdraw(requestId: string): Promise<void>;
}

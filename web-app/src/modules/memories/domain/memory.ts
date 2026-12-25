/** `created_by` is null for old rows and deleted accounts; both partners may edit those. */
export interface Memory {
  id: string;
  title: string;
  description: string;
  location: string | null;
  date: Date;
  mood: string;
  /** Storage paths of encrypted photos, cover first, at most three. */
  photoRefs: string[];
  isPinned: boolean;
  createdBy: string | null;
  comments: MemoryComment[];
  /** The server's edit counter; an edit names the version it started from. */
  version: number;
}

export interface MemoryComment {
  id: string;
  authorId: string | null;
  authorName: string;
  content: string;
  date: Date;
  isPinned: boolean;
}

export type MemoryContent = Pick<Memory, 'title' | 'description' | 'location' | 'date' | 'mood' | 'photoRefs'>;
export type NewComment = Pick<MemoryComment, 'id' | 'authorName' | 'content' | 'date'>;

/** The phone's moods. */
export const memoryMoods = ['😍', '🥳', '😂', '😢', '🏠'] as const;

/** The last memory seen. `date` is the database's own text: a `Date` would drop its microseconds and skip rows. */
export interface MemoryCursor {
  date: string;
  id: string;
}

export interface MemoryPage {
  memories: Memory[];
  /** Null on the last page. */
  next: MemoryCursor | null;
}

export interface MemoryRepository {
  /** Newest first. */
  list(coupleId: string, page: { after?: MemoryCursor; limit: number; withPhotos?: boolean }): Promise<MemoryPage>;
  /** From `from` up to but not including `to`, oldest first. */
  listBetween(coupleId: string, from: Date, to: Date): Promise<Memory[]>;
  get(id: string): Promise<Memory | null>;
  /** Safe to repeat with the same id. */
  create(coupleId: string, memory: MemoryContent & { id: string }): Promise<void>;
  /** Fails with `conflict` when the memory changed since `expectedVersion`. */
  update(id: string, expectedVersion: number, content: MemoryContent): Promise<void>;
  /** The author's own; a partner files a deletion request instead. The server removes the photos. */
  delete(id: string): Promise<void>;
  setPinned(id: string, pinned: boolean): Promise<void>;
  addComment(memoryId: string, comment: NewComment): Promise<void>;
  deleteComment(memoryId: string, commentId: string): Promise<void>;
  toggleCommentPin(memoryId: string, commentId: string): Promise<void>;
}

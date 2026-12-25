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

/** Rows are read newest first and resumed after the last one seen. */
export interface MemoryCursor {
  date: Date;
  id: string;
}

export interface MemoryRepository {
  list(coupleId: string, page: { after?: MemoryCursor; limit: number }): Promise<Memory[]>;
  get(id: string): Promise<Memory | null>;
  create(coupleId: string, memory: MemoryContent & { id: string }): Promise<void>;
  /** Fails with `conflict` when the memory changed since `expectedVersion`. */
  update(id: string, expectedVersion: number, content: MemoryContent): Promise<{ version: number; removedRefs: string[] }>;
  /** The author's own; a partner files a deletion request instead. */
  delete(id: string): Promise<void>;
  setPinned(id: string, pinned: boolean): Promise<void>;
  addComment(memoryId: string, comment: Pick<MemoryComment, 'id' | 'authorName' | 'content' | 'date'>): Promise<void>;
  deleteComment(memoryId: string, commentId: string): Promise<void>;
  toggleCommentPin(memoryId: string, commentId: string): Promise<void>;
}

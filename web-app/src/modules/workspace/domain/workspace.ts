import type { WallClock } from '@/core/dates/wall-clock';

export interface Member {
  id: string;
  name: string | null;
  /** Storage path of an encrypted photo, not a URL. */
  avatarRef: string | null;
}

/** The couple's shared space. A user belongs to at most one. */
export interface Workspace {
  id: string;
  status: 'waiting' | 'active' | 'disconnected' | 'archived';
  title: string | null;
  startDate: WallClock | null;
  me: Member;
  /** This user finished the phone's setup for this couple. */
  isSetUp: boolean;
  /** Null until someone joins, or after they leave. */
  partner: Member | null;
}

export interface WorkspaceRepository {
  /** Null when the user is in no couple. */
  getMine(userId: string): Promise<Workspace | null>;
}

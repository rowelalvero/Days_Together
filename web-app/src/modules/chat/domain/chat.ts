export interface ChatMessage {
  id: string;
  /** Null when the sender deleted their account. */
  senderId: string | null;
  content: string;
  /** Set by the server; a client's clock is ignored. */
  createdAt: Date;
}

export interface ChatRepository {
  /** Newest first. */
  list(coupleId: string, page: { before?: { createdAt: Date; id: string }; limit: number }): Promise<ChatMessage[]>;
  /** The caller makes the id, so sending again after a lost reply can't duplicate. */
  send(coupleId: string, message: { id: string; senderId: string; content: string }): Promise<void>;
  /** Your own messages only. */
  edit(id: string, content: string): Promise<void>;
  delete(id: string): Promise<void>;
}

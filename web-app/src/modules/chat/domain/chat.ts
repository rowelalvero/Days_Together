export interface ChatMessage {
  id: string;
  /** Null when the sender deleted their account. */
  senderId: string | null;
  content: string;
  /** Set by the server; a client's clock is ignored. */
  createdAt: Date;
}

/** The time as the database wrote it: a Date would drop its microseconds and skip messages. */
export interface ChatCursor {
  createdAt: string;
  id: string;
}

export interface ChatPage {
  /** Newest first. */
  messages: ChatMessage[];
  /** Null at the beginning of the conversation. */
  next: ChatCursor | null;
}

export type OutgoingMessage = Pick<ChatMessage, 'id' | 'content'> & { senderId: string };

export interface ChatRepository {
  list(coupleId: string, page: { before?: ChatCursor; limit: number }): Promise<ChatPage>;
  /** The caller makes the id, so sending again after a lost reply can't duplicate. Gives the stored message. */
  send(coupleId: string, message: OutgoingMessage): Promise<ChatMessage>;
  /** Your own messages only. */
  delete(id: string): Promise<void>;
}

/** The phone mirrors a scrapbook note into the chat as a reference to it. Both prefixes are in use. */
export const isScrapbookNote = (content: string) => /^(scrapbook|\[scrapbook\]):\s*\S/.test(content);

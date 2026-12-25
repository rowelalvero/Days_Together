import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { ChatMessage, ChatRepository, OutgoingMessage } from '../domain/chat';

export class ChatActions {
  constructor(
    private readonly chat: ChatRepository,
    private readonly notices: PartnerNotifier,
  ) {}

  async send(coupleId: string, message: OutgoingMessage): Promise<ChatMessage> {
    const sent = await this.chat.send(coupleId, message);
    void this.notices.notify('chatMessage');
    return sent;
  }
}

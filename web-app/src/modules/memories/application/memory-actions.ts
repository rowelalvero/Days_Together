import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { MemoryContent, MemoryRepository, NewComment } from '../domain/memory';

/** The writes that also tell the partner. Editing, pinning and deleting don't, as on the phone. */
export class MemoryActions {
  constructor(
    private readonly memories: MemoryRepository,
    private readonly notices: PartnerNotifier,
  ) {}

  async share(coupleId: string, memory: MemoryContent & { id: string }): Promise<void> {
    await this.memories.create(coupleId, memory);
    void this.notices.notify('memoryAdded', memory.id);
  }

  async addNote(memoryId: string, note: NewComment): Promise<void> {
    await this.memories.addComment(memoryId, note);
    void this.notices.notify('memoryNote', memoryId);
  }
}

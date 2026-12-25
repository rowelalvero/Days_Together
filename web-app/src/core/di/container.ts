import type { SupabaseClient } from '@supabase/supabase-js';
import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { LiveFeed } from '@/core/realtime/live-feed';
import { SupabaseLiveFeed } from '@/core/realtime/supabase-live-feed';
import type { BucketListRepository, CalendarRepository } from '@/modules/activities';
import { BucketListActions } from '@/modules/activities/application/bucket-list-actions';
import { CalendarActions } from '@/modules/activities/application/calendar-actions';
import { SupabaseBucketListRepository } from '@/modules/activities/infrastructure/supabase-bucket-list-repository';
import { SupabaseCalendarRepository } from '@/modules/activities/infrastructure/supabase-calendar-repository';
import type { AnniversaryRepository } from '@/modules/anniversary';
import { SupabaseAnniversaryRepository } from '@/modules/anniversary/infrastructure/supabase-anniversary-repository';
import type { AuthGateway } from '@/modules/authentication';
import { SupabaseAuthGateway } from '@/modules/authentication/infrastructure/supabase-auth-gateway';
import type { ChatRepository } from '@/modules/chat';
import { ChatActions } from '@/modules/chat/application/chat-actions';
import { SupabaseChatRepository } from '@/modules/chat/infrastructure/supabase-chat-repository';
import type { DailyQuestionRepository } from '@/modules/dashboard';
import { DailyQuestionActions } from '@/modules/dashboard/application/daily-question-actions';
import { SupabaseDailyQuestionRepository } from '@/modules/dashboard/infrastructure/supabase-daily-question-repository';
import type { DeletionRequestRepository } from '@/modules/deletion-requests';
import { DeletionActions } from '@/modules/deletion-requests/application/deletion-actions';
import { SupabaseDeletionRequestRepository } from '@/modules/deletion-requests/infrastructure/supabase-deletion-request-repository';
import type { MemoryRepository } from '@/modules/memories';
import { MemoryActions } from '@/modules/memories/application/memory-actions';
import { SupabaseMemoryRepository } from '@/modules/memories/infrastructure/supabase-memory-repository';
import type { PhotoKeyBackupSource, PhotoKeyOpener, PhotoKeyStore, PhotoStore } from '@/modules/photos';
import { PhotoVault } from '@/modules/photos/application/photo-vault';
import { DeviceKeyStore } from '@/modules/photos/infrastructure/device-key-store';
import { SupabasePhotoStore } from '@/modules/photos/infrastructure/supabase-photo-store';
import { WorkerKeyOpener } from '@/modules/photos/infrastructure/worker-key-opener';
import type { SettingsRepository } from '@/modules/settings';
import { ProfileActions } from '@/modules/settings/application/profile-actions';
import { SupabaseSettingsRepository } from '@/modules/settings/infrastructure/supabase-settings-repository';
import type { WorkspaceRepository } from '@/modules/workspace';
import { SupabaseWorkspaceRepository } from '@/modules/workspace/infrastructure/supabase-workspace-repository';

/** What infrastructure provides, by interface. Tests supply their own. */
export interface Ports {
  auth: AuthGateway;
  workspace: WorkspaceRepository;
  notices: PartnerNotifier;
  live: LiveFeed;
  memories: MemoryRepository;
  deletionRequests: DeletionRequestRepository;
  bucketList: BucketListRepository;
  calendar: CalendarRepository;
  anniversary: AnniversaryRepository;
  chat: ChatRepository;
  photoFiles: PhotoStore & PhotoKeyBackupSource;
  photoKeyOpener: PhotoKeyOpener;
  photoKeys: PhotoKeyStore;
  settings: SettingsRepository;
  dailyQuestions: DailyQuestionRepository;
}

/** What the app can reach: the ports, and the actions built on them. */
export type Container = ReturnType<typeof withActions>;

export function withActions(ports: Ports) {
  const photoVault = new PhotoVault(ports.photoFiles, ports.photoFiles, ports.photoKeyOpener, ports.photoKeys);
  return {
    ...ports,
    memoryActions: new MemoryActions(ports.memories, ports.notices),
    deletionActions: new DeletionActions(ports.deletionRequests, ports.notices),
    bucketListActions: new BucketListActions(ports.bucketList, ports.notices),
    calendarActions: new CalendarActions(ports.calendar, ports.notices),
    chatActions: new ChatActions(ports.chat, ports.notices),
    photoVault,
    profileActions: new ProfileActions(ports.settings, photoVault, ports.notices),
    dailyQuestionActions: new DailyQuestionActions(ports.dailyQuestions, ports.notices),
  };
}

/**
 * The composition root: the only place that picks implementations. Pure, so
 * the caller decides the lifetime: one per request on the server, one per
 * signed-in session in the browser.
 */
export function createContainer({ supabase, notices }: { supabase: SupabaseClient; notices: PartnerNotifier }): Container {
  return withActions({
    auth: new SupabaseAuthGateway(supabase),
    workspace: new SupabaseWorkspaceRepository(supabase),
    notices,
    live: new SupabaseLiveFeed(supabase),
    memories: new SupabaseMemoryRepository(supabase),
    deletionRequests: new SupabaseDeletionRequestRepository(supabase),
    bucketList: new SupabaseBucketListRepository(supabase),
    calendar: new SupabaseCalendarRepository(supabase),
    anniversary: new SupabaseAnniversaryRepository(supabase),
    chat: new SupabaseChatRepository(supabase),
    photoFiles: new SupabasePhotoStore(supabase),
    photoKeyOpener: new WorkerKeyOpener(),
    photoKeys: new DeviceKeyStore(),
    settings: new SupabaseSettingsRepository(supabase),
    dailyQuestions: new SupabaseDailyQuestionRepository(supabase),
  });
}

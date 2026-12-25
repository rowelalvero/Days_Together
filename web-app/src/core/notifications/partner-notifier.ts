/** Every notice the server knows; it picks the text. Checked against notices.ts. */
export const partnerNotices = [
  'profilePhotoUpdated', 'paired', 'unlinked', 'chatMessage', 'loveNote', 'photoNote', 'doodle',
  'memoryAdded', 'memoryNote', 'bucketListAdded', 'bucketListUpdated', 'bucketListCompleted',
  'bucketListDeleted', 'calendarEventAdded', 'calendarEventUpdated', 'calendarEventDeleted',
  'timeCapsuleCreated', 'timeCapsuleOpened', 'moodShared', 'promptAnswered', 'promptCompleted',
  'topicCardAdded', 'topicCardFavorited', 'deletionRequested', 'deletionApproved', 'deletionDeclined',
] as const;

export type PartnerNotice = (typeof partnerNotices)[number];

export interface PartnerNotifier {
  /** Best effort: the write already happened, so a failure must not undo it. */
  notify(notice: PartnerNotice, itemId?: string): Promise<void>;
}

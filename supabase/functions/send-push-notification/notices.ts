// What a partner notification may say (audit F-09, F-10).
//
// The text is chosen HERE, never taken from the request: a notification
// shows on the lock screen and passes through Google's servers, so it says
// only what happened, never what anyone wrote. Current apps name a notice
// from this catalog. Older builds send their own title and body, which are
// ignored: they get the generic text for their feature instead.
//
// NOTICES mirrors the PartnerNotice enum in
// lib/core/notifications/partner_notice.dart; test/partner_notice_test.dart
// fails if the two drift apart.

export interface Notice {
  feature: string;
  title: string;
  body: string;
}

export const NOTICES: Record<string, Notice> = {
  profilePhotoUpdated: { feature: 'relationship', title: 'Profile Photo Updated 📸', body: 'Your partner updated their profile photo.' },
  paired: { feature: 'relationship', title: 'Connected! 💞', body: 'You and your partner are now paired!' },
  unlinked: { feature: 'relationship', title: 'Relationship Unlinked 💔', body: 'Your partner has unlinked from the relationship.' },
  chatMessage: { feature: 'chat', title: 'New Love Note 💖', body: 'Your partner sent you a message.' },
  loveNote: { feature: 'love_notes', title: 'New Love Note ✍️', body: 'Your partner sent you a new love note!' },
  photoNote: { feature: 'love_notes', title: 'New Photo Note 📷', body: 'Your partner shared a new photo note!' },
  doodle: { feature: 'doodle_notes', title: 'New Doodle 🎨', body: 'Your partner sent you a new doodle!' },
  memoryAdded: { feature: 'timeline', title: 'New Memory Shared 📸', body: 'Your partner added a new memory.' },
  memoryNote: { feature: 'timeline', title: 'New Note on a Memory 💬', body: 'Your partner left a note on a memory.' },
  bucketListAdded: { feature: 'bucket_list', title: 'New Bucket List Idea', body: 'Your partner added a new bucket list idea.' },
  bucketListUpdated: { feature: 'bucket_list', title: 'Bucket List Updated', body: 'Your partner updated a bucket list item.' },
  bucketListCompleted: { feature: 'bucket_list', title: 'Bucket List Completed! 🎉', body: 'Your partner completed a bucket list item.' },
  bucketListDeleted: { feature: 'bucket_list', title: 'Bucket List Item Deleted', body: 'Your partner deleted a bucket list item.' },
  calendarEventAdded: { feature: 'calendar', title: 'New Calendar Event 📅', body: 'Your partner added an event.' },
  calendarEventUpdated: { feature: 'calendar', title: 'Calendar Event Updated 📅', body: 'Your partner updated an event.' },
  calendarEventDeleted: { feature: 'calendar', title: 'Calendar Event Deleted 📅', body: 'Your partner removed a calendar event.' },
  timeCapsuleCreated: { feature: 'time_capsule', title: 'Time Capsule Created ⏳', body: 'Your partner locked a new time capsule for you both.' },
  timeCapsuleOpened: { feature: 'time_capsule', title: 'Time Capsule Opened 🔓', body: 'Your partner opened a time capsule!' },
  moodShared: { feature: 'love_meter', title: 'Mood Shared 💖', body: 'Your partner shared their mood today.' },
  promptAnswered: { feature: 'daily_prompt', title: 'Connection Prompt Answered 💬', body: "Your partner answered today's connection prompt." },
  promptCompleted: { feature: 'daily_prompt', title: 'Connection Prompt Completed 💬', body: "Both of you have completed today's connection prompt!" },
  topicCardAdded: { feature: 'topic_cards', title: 'New Topic Card Added 🃏', body: 'Your partner added a custom topic card.' },
  topicCardFavorited: { feature: 'topic_cards', title: 'Topic Card Favorited 💖', body: 'Your partner favorited a topic card!' },
  deletionRequested: { feature: 'deletion_requests', title: 'Deletion request', body: 'Your partner asked to delete something you added.' },
  deletionApproved: { feature: 'deletion_requests', title: 'Request approved', body: 'Your partner deleted what you asked about.' },
  deletionDeclined: { feature: 'deletion_requests', title: 'Request declined', body: 'Your partner kept what you asked about.' },
};

/** What an older build's request gets, by the feature it names. */
export const LEGACY_BY_FEATURE: Record<string, Notice> = {
  relationship: { feature: 'relationship', title: 'Days Together 💞', body: 'Your partner updated your relationship.' },
  chat: NOTICES.chatMessage,
  love_notes: NOTICES.loveNote,
  doodle_notes: NOTICES.doodle,
  timeline: { feature: 'timeline', title: 'Timeline Updated 📸', body: 'Your partner added to your timeline.' },
  memories: { feature: 'timeline', title: 'Timeline Updated 📸', body: 'Your partner added to your timeline.' },
  bucket_list: { feature: 'bucket_list', title: 'Bucket List Updated', body: 'Your partner updated the bucket list.' },
  calendar: { feature: 'calendar', title: 'Calendar Updated 📅', body: 'Your partner updated the calendar.' },
  time_capsule: { feature: 'time_capsule', title: 'Time Capsules ⏳', body: 'Your partner did something with a time capsule.' },
  love_meter: NOTICES.moodShared,
  daily_prompt: NOTICES.promptAnswered,
  topic_cards: { feature: 'topic_cards', title: 'Topic Cards 🃏', body: 'Your partner updated your topic cards.' },
  deletion_requests: { feature: 'deletion_requests', title: 'Deletion requests', body: 'Your partner responded about a deletion request.' },
};

/** Requests larger than this are refused before being parsed. */
export const MAX_REQUEST_BYTES = 4096;

/** Notifications one user may send per window (the rest get 429). */
export const RATE_LIMIT = 30;
export const RATE_WINDOW = '1 minute';

const ITEM_ID = /^[A-Za-z0-9_-]{1,64}$/;

export type Resolved =
  | { ok: true; notice: Notice; itemId: string | null }
  | { ok: false; error: string };

/**
 * Decides what to send for a request body: a known notice by name, or an
 * older build's request by its feature. Anything else is refused. The
 * request's own title, body and data are never used.
 */
export function resolveNotification(request: unknown): Resolved {
  if (request === null || typeof request !== 'object' || Array.isArray(request)) {
    return { ok: false, error: 'Invalid request' };
  }
  const { notice, feature, item_id } = request as Record<string, unknown>;

  let resolved: Notice | undefined;
  if (notice !== undefined && notice !== null) {
    if (typeof notice !== 'string' || !Object.hasOwn(NOTICES, notice)) {
      return { ok: false, error: 'Unknown notice' };
    }
    resolved = NOTICES[notice];
  } else if (typeof feature === 'string' && Object.hasOwn(LEGACY_BY_FEATURE, feature)) {
    resolved = LEGACY_BY_FEATURE[feature];
  } else {
    return { ok: false, error: 'Unknown notice' };
  }

  if (item_id === undefined || item_id === null || item_id === '') {
    return { ok: true, notice: resolved, itemId: null };
  }
  if (typeof item_id !== 'string' || !ITEM_ID.test(item_id)) {
    return { ok: false, error: 'Invalid item_id' };
  }
  return { ok: true, notice: resolved, itemId: item_id };
}

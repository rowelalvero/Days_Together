/// Every push notification one partner's action can send the other (audit
/// F-09).
///
/// A notification is shown on the lock screen, and its text passes through
/// Google's push servers on the way. So it says only *what happened*, never
/// what anyone wrote: no titles, notes, messages, questions or dates. The
/// partner taps it and reads the content in the app.
///
/// The texts are constants in this enum, so no call site can put user data
/// into a notification: there is nowhere to pass it.
/// `NotificationService.sendPartnerNotification` takes only a [PartnerNotice].
enum PartnerNotice {
  // Relationship
  profilePhotoUpdated(
    'relationship',
    'Profile Photo Updated 📸',
    'Your partner updated their profile photo.',
  ),
  paired(
    'relationship',
    'Connected! 💞',
    'You and your partner are now paired!',
  ),
  unlinked(
    'relationship',
    'Relationship Unlinked 💔',
    'Your partner has unlinked from the relationship.',
  ),

  // Chat and note-its
  chatMessage('chat', 'New Love Note 💖', 'Your partner sent you a message.'),
  loveNote(
    'love_notes',
    'New Love Note ✍️',
    'Your partner sent you a new love note!',
  ),
  photoNote(
    'love_notes',
    'New Photo Note 📷',
    'Your partner shared a new photo note!',
  ),
  doodle(
    'doodle_notes',
    'New Doodle 🎨',
    'Your partner sent you a new doodle!',
  ),

  // Timeline
  memoryAdded(
    'timeline',
    'New Memory Shared 📸',
    'Your partner added a new memory.',
  ),
  memoryNote(
    'timeline',
    'New Note on a Memory 💬',
    'Your partner left a note on a memory.',
  ),

  // Bucket list
  bucketListAdded(
    'bucket_list',
    'New Bucket List Idea',
    'Your partner added a new bucket list idea.',
  ),
  bucketListUpdated(
    'bucket_list',
    'Bucket List Updated',
    'Your partner updated a bucket list item.',
  ),
  bucketListCompleted(
    'bucket_list',
    'Bucket List Completed! 🎉',
    'Your partner completed a bucket list item.',
  ),
  bucketListDeleted(
    'bucket_list',
    'Bucket List Item Deleted',
    'Your partner deleted a bucket list item.',
  ),

  // Calendar
  calendarEventAdded(
    'calendar',
    'New Calendar Event 📅',
    'Your partner added an event.',
  ),
  calendarEventUpdated(
    'calendar',
    'Calendar Event Updated 📅',
    'Your partner updated an event.',
  ),
  calendarEventDeleted(
    'calendar',
    'Calendar Event Deleted 📅',
    'Your partner removed a calendar event.',
  ),

  // Time capsules
  timeCapsuleCreated(
    'time_capsule',
    'Time Capsule Created ⏳',
    'Your partner locked a new time capsule for you both.',
  ),
  timeCapsuleOpened(
    'time_capsule',
    'Time Capsule Opened 🔓',
    'Your partner opened a time capsule!',
  ),

  // Mood and daily prompt
  moodShared(
    'love_meter',
    'Mood Shared 💖',
    'Your partner shared their mood today.',
  ),
  promptAnswered(
    'daily_prompt',
    'Connection Prompt Answered 💬',
    "Your partner answered today's connection prompt.",
  ),
  promptCompleted(
    'daily_prompt',
    'Connection Prompt Completed 💬',
    "Both of you have completed today's connection prompt!",
  ),

  // Topic cards
  topicCardAdded(
    'topic_cards',
    'New Topic Card Added 🃏',
    'Your partner added a custom topic card.',
  ),
  topicCardFavorited(
    'topic_cards',
    'Topic Card Favorited 💖',
    'Your partner favorited a topic card!',
  ),

  // Deletion requests
  deletionRequested(
    'deletion_requests',
    'Deletion request',
    'Your partner asked to delete something you added.',
  ),
  deletionApproved(
    'deletion_requests',
    'Request approved',
    'Your partner deleted what you asked about.',
  ),
  deletionDeclined(
    'deletion_requests',
    'Request declined',
    'Your partner kept what you asked about.',
  );

  const PartnerNotice(this.feature, this.title, this.body);

  /// Which notification setting governs it, and where a tap goes.
  final String feature;
  final String title;
  final String body;
}

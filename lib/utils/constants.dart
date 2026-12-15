/// Names shared by the whole hub module, kept in one place so a typo
/// cannot point two files at different collections.
class Collections {
  static const challenges = 'challenges';
  static const announcements = 'announcements';
  static const schedules = 'workout_schedule';
  static const deviceTokens = 'device_tokens';
}

/// Every signed-in device subscribes to this FCM topic.
const kHubTopic = 'fitai_updates';

/// Android notification channel used for hub alerts.
const kChannelId = 'fitai_updates';
const kChannelName = 'FitAi updates';

const kWeekDays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

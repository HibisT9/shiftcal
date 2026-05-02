/// Application-wide constants for ShiftCal.
class AppConstants {
  AppConstants._();

  static const String appName = 'ShiftCal';

  // ---------------------------------------------------------------------------
  // Storage keys (used by StorageService)
  // ---------------------------------------------------------------------------

  static const String keyShiftTypes = 'shift_types';
  static const String keyPatterns = 'patterns';
  static const String keyManualEntries = 'manual_entries';
  static const String keyNotificationsEnabled = 'notifications_enabled';
  static const String keyNotifyBefore = 'notify_before_minutes';
  static const String keyActivePatternId = 'active_pattern_id';
  static const String keyDarkMode = 'dark_mode';
  static const String keyGoogleDriveSyncEnabled = 'google_drive_sync';
  static const String googleDriveFileName = 'shiftcal_backup.json';

  // ---------------------------------------------------------------------------
  // Default shift types
  // Provided as JSON-compatible maps so they can be decoded by ShiftType.fromJson.
  // ---------------------------------------------------------------------------

  /// 주간 근무 (Day shift)   07:00–15:00  blue
  /// 저녁 근무 (Evening shift) 15:00–23:00  orange
  /// 야간 근무 (Night shift)  23:00–07:00  indigo
  /// 비번 (Day off)            — just a label, no time range used
  static const Map<String, dynamic> defaultShiftTypes = {
    'day': {
      'id': 'day',
      'name': '주간',
      'startTime': '07:00',
      'endTime': '15:00',
      'colorValue': 0xFF1976D2, // Colors.blue[700]
    },
    'evening': {
      'id': 'evening',
      'name': '저녁',
      'startTime': '15:00',
      'endTime': '23:00',
      'colorValue': 0xFFF57C00, // Colors.orange[700]
    },
    'night': {
      'id': 'night',
      'name': '야간',
      'startTime': '23:00',
      'endTime': '07:00',
      'colorValue': 0xFF303F9F, // Colors.indigo[700]
    },
    'off': {
      'id': 'off',
      'name': '비번',
      'startTime': '00:00',
      'endTime': '00:00',
      'colorValue': 0xFF757575, // Colors.grey[600]
    },
  };

  // ---------------------------------------------------------------------------
  // Default patterns
  // ---------------------------------------------------------------------------

  /// A classic 4-team, 3-shift rotating schedule.
  /// Sequence: 주간 → 주간 → 저녁 → 저녁 → 야간 → 야간 → 비번 → 비번
  static const List<Map<String, dynamic>> defaultPatterns = [
    {
      'id': 'pattern_4team_3shift',
      'name': '4조 3교대',
      'sequence': [
        'day',
        'day',
        'evening',
        'evening',
        'night',
        'night',
        null, // day off
        null, // day off
      ],
      'startDate': '2024-01-01T00:00:00.000',
      'isActive': false,
    },
    {
      'id': 'pattern_2team_alternating',
      'name': '2조 교대 (격일)',
      'sequence': [
        'day',
        null, // rest day
      ],
      'startDate': '2024-01-01T00:00:00.000',
      'isActive': false,
    },
    {
      'id': 'pattern_fixed_day',
      'name': '주간 고정',
      'sequence': [
        'day',
        'day',
        'day',
        'day',
        'day',
        null, // Saturday off
        null, // Sunday off
      ],
      'startDate': '2024-01-01T00:00:00.000',
      'isActive': false,
    },
  ];

  // ---------------------------------------------------------------------------
  // Notification defaults
  // ---------------------------------------------------------------------------

  /// Default minutes before shift start to fire a reminder.
  static const int defaultNotifyBeforeMinutes = 30;

  /// Notification channel ID for Android.
  static const String notificationChannelId = 'shift_reminders';

  /// Notification channel name (shown in Android settings).
  static const String notificationChannelName = '교대 알림';

  /// Notification channel description.
  static const String notificationChannelDescription =
      '교대 근무 시작 전 알림을 제공합니다.';
}

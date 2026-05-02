import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../utils/constants.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (kIsWeb) return; // Web platform does not support local notifications
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _setLocalTimezone();
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: darwinSettings,
      macOS: darwinSettings,
    );
    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  Future<void> scheduleShiftReminder(
    DateTime shiftDate, String shiftName, String startTime,
    int minutesBefore, int notifId,
  ) async {
    if (kIsWeb || !_initialized) return;
    final parts = startTime.split(':');
    if (parts.length != 2) return;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return;
    final shiftStart = DateTime(shiftDate.year, shiftDate.month, shiftDate.day, hour, minute);
    final notifyAt = shiftStart.subtract(Duration(minutes: minutesBefore));
    final tz_notifyAt = tz.TZDateTime.from(notifyAt, tz.local);
    if (tz_notifyAt.isBefore(tz.TZDateTime.now(tz.local))) return;
    const darwinDetails = DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        AppConstants.notificationChannelId, AppConstants.notificationChannelName,
        channelDescription: AppConstants.notificationChannelDescription,
        importance: Importance.high, priority: Priority.high,
      ),
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
    final body = minutesBefore > 0 ? '$minutesBefore분 후 $shiftName 근무가 시작됩니다.' : '$shiftName 근무가 지금 시작됩니다.';
    await _plugin.zonedSchedule(notifId, 'ShiftCal — $shiftName 알림', body, tz_notifyAt, details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelAll() async {
    if (kIsWeb || !_initialized) return;
    await _plugin.cancelAll();
  }

  void _setLocalTimezone() {
    try {
      final name = DateTime.now().timeZoneName;
      tz.setLocalLocation(tz.timeZoneDatabase.locations[name] ?? tz.timeZoneDatabase.locations['Asia/Seoul']!);
    } catch (_) {
      tz.setLocalLocation(tz.timeZoneDatabase.locations['Asia/Seoul']!);
    }
  }
}

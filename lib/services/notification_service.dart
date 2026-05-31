import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._internal();

  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String channelId = 'codify_learning';
  static const String channelName = 'Codify Learning';
  static const String channelDescription =
      'Lesson reminders and new content alerts.';

  bool _initialized = false;
  bool _timeZoneInitialized = false;

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return;
    }
    _initializeTimeZone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    try {
      await _plugin.initialize(settings);

      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      await _plugin
          .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);

      _initialized = true;
    } catch (e) {
      debugPrint('Local notifications unavailable: $e');
    }
  }

  Future<void> showNewContentAlert({
    required String title,
    required String body,
  }) {
    return _show(id: 1001, title: title, body: body);
  }

  Future<void> showLessonResumeReminder(String lessonTitle) {
    return _show(
      id: 1002,
      title: 'Resume your lesson',
      body: 'Continue "$lessonTitle" from where you stopped.',
    );
  }

  Future<void> showPracticeReminder() {
    return _show(
      id: 1003,
      title: 'Keep learning',
      body: 'Open Codify and keep your practice streak moving.',
    );
  }

  Future<void> scheduleLessonReminder({
    required String lessonId,
    required String lessonTitle,
    required String languageName,
    Duration delay = const Duration(hours: 2),
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (!_initialized) return;

    final scheduledAt = tz.TZDateTime.now(tz.local).add(delay);
    await _plugin.zonedSchedule(
      _lessonReminderId(lessonId),
      'Your $languageName lesson is waiting',
      'Finish "$lessonTitle" and keep your coding streak alive.',
      scheduledAt,
      _notificationDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'lesson:$lessonId',
    );
  }

  Future<void> cancelLessonReminder(String lessonId) async {
    if (kIsWeb) return;
    await initialize();
    if (!_initialized) return;
    await _plugin.cancel(_lessonReminderId(lessonId));
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) return;
    await initialize();
    if (!_initialized) return;

    final details = _notificationDetails();

    await _plugin.show(id, title, body, details);
  }

  NotificationDetails _notificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();
    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );

    return details;
  }

  void _initializeTimeZone() {
    if (_timeZoneInitialized) return;
    tz_data.initializeTimeZones();
    _timeZoneInitialized = true;
  }

  int _lessonReminderId(String lessonId) {
    final hash = lessonId.codeUnits.fold<int>(
      17,
      (value, unit) => (value * 31 + unit) & 0x3fffffff,
    );
    return 200000 + (hash % 700000);
  }
}

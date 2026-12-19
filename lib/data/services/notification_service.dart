import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../domain/services/reminder_planner.dart';

/// Reminders scheduled on the phone itself.
///
/// They need no server and no network, and they fire at the user's local
/// time even if the app hasn't been opened for days.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _channel = AndroidNotificationChannel(
    'streak_reminders',
    'Streak reminders',
    description: 'A nudge before your streak ends, and about issues you started.',
    importance: Importance.high,
  );

  static const _testBody = 'This is how Codlingo will remind you before your streak ends.';

  // The app's accent; tints the small icon.
  static const _accent = Color(0xFFFF7A30);

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _starting;
  bool _available = false;
  String? _launchRoute;

  // Schedule changes run one at a time, so the phone always ends up with the
  // latest plan even when two arrive close together.
  Future<void> _queue = Future.value();

  /// Called when the user taps a notification while the app is running.
  void Function(String route)? onOpenRoute;

  bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Safe to call more than once; every caller waits for the same start-up.
  Future<void> init() {
    if (!_supported) return Future.value();
    return _starting ??= _start();
  }

  Future<void> _start() async {
    try {
      await _plugin.initialize(
        const InitializationSettings(android: AndroidInitializationSettings('ic_stat_codlingo')),
        onDidReceiveNotificationResponse: (response) {
          final route = response.payload;
          if (route != null && route.startsWith('/')) onOpenRoute?.call(route);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launchRoute = launch!.notificationResponse?.payload;
      }
      await _android?.createNotificationChannel(_channel);
      _available = true;
    } catch (error) {
      debugPrint('Notifications unavailable: $error');
    }
  }

  /// The screen to open if the app was launched by tapping a notification.
  String? takeLaunchRoute() {
    final route = _launchRoute;
    _launchRoute = null;
    return route;
  }

  /// Shows the system permission prompt on Android 13+. True if allowed.
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await init();
    if (!_available) return false;
    try {
      final granted = await _android?.requestNotificationsPermission();
      return granted ?? await areEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<bool> areEnabled() async {
    if (!_supported) return false;
    await init();
    if (!_available) return false;
    try {
      return await _android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Whether Android lets reminders fire at the exact minute.
  ///
  /// Without this, Android 12 and later may deliver them up to an hour late.
  /// It's allowed by default before Android 14; from 14 on the user grants it
  /// under "Alarms & reminders".
  Future<bool> canScheduleExact() async {
    if (!_supported) return false;
    await init();
    if (!_available) return false;
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android's "Alarms & reminders" page for Codlingo. True if allowed.
  Future<bool> requestExact() async {
    if (!_supported) return false;
    await init();
    if (!_available) return false;
    try {
      return await _android?.requestExactAlarmsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Replaces every scheduled reminder with [reminders].
  Future<void> apply(List<PlannedReminder> reminders) {
    if (!_supported) return Future.value();
    return _queue = _queue.then((_) => _replace(reminders));
  }

  Future<void> _replace(List<PlannedReminder> reminders) async {
    await init();
    if (!_available) return;
    for (final id in ReminderPlanner.allIds) {
      try {
        await _plugin.cancel(id);
      } catch (_) {}
    }
    if (reminders.isEmpty) return;

    final mode =
        await canScheduleExact()
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle;
    // The plugin refuses times that have passed, which can happen if the plan
    // was made just before the reminder time.
    final earliest = DateTime.now().add(const Duration(seconds: 5));
    for (final reminder in reminders) {
      if (!reminder.at.isAfter(earliest)) continue;
      try {
        await _plugin.zonedSchedule(
          reminder.id,
          reminder.title,
          reminder.body,
          tz.TZDateTime.from(reminder.at, tz.UTC),
          _details(reminder.body),
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
          payload: reminder.route,
        );
      } catch (error) {
        // One bad reminder shouldn't stop the rest from being scheduled.
        debugPrint('Could not schedule reminder ${reminder.id}: $error');
      }
    }
  }

  /// Sends one right away, so the user can see what reminders look like.
  Future<bool> showTest() async {
    if (!_supported) return false;
    await init();
    if (!_available) return false;
    try {
      await _plugin.show(
        ReminderPlanner.testId,
        'Reminders are on',
        _testBody,
        _details(_testBody),
        payload: '/home',
      );
      return true;
    } catch (error) {
      debugPrint('Could not show test notification: $error');
      return false;
    }
  }

  Future<void> cancelAll() => apply(const []);

  NotificationDetails _details(String body) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        icon: 'ic_stat_codlingo',
        color: _accent,
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }
}

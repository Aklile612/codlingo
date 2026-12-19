import 'package:codlingo/data/services/notification_service.dart';
import 'package:codlingo/domain/services/reminder_planner.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs NotificationService against a fake Android side of the plugin and
/// checks what it asks Android to do.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];
  var exactAllowed = false;

  setUpAll(() async {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        calls.add(call);
        switch (call.method) {
          case 'initialize':
            return true;
          case 'canScheduleExactNotifications':
            return exactAllowed;
          default:
            return null;
        }
      },
    );
    await NotificationService.instance.init();
  });

  setUp(() {
    calls.clear();
    exactAllowed = false;
  });

  PlannedReminder reminder(int id, DateTime at) =>
      PlannedReminder(id: id, at: at, title: 'Title $id', body: 'Body', route: '/home');

  List<int> scheduledIds() => [
    for (final call in calls)
      if (call.method == 'zonedSchedule') (call.arguments as Map)['id'] as int,
  ];

  String scheduleModeOf(MethodCall call) =>
      ((call.arguments as Map)['platformSpecifics'] as Map)['scheduleMode'] as String;

  test('a reminder whose time has passed is skipped and the rest are still scheduled', () async {
    final now = DateTime.now();
    await NotificationService.instance.apply([
      reminder(100, now.subtract(const Duration(minutes: 1))),
      reminder(101, now.add(const Duration(days: 1))),
      reminder(102, now.add(const Duration(days: 2))),
    ]);

    expect(scheduledIds(), [101, 102]);
  });

  test('every old reminder is cancelled before the new plan is scheduled', () async {
    await NotificationService.instance.apply([
      reminder(101, DateTime.now().add(const Duration(days: 1))),
    ]);

    final cancelled = [
      for (final call in calls)
        if (call.method == 'cancel') (call.arguments as Map)['id'] as int,
    ];
    expect(cancelled, ReminderPlanner.allIds);
    final lastCancel = calls.lastIndexWhere((call) => call.method == 'cancel');
    final firstSchedule = calls.indexWhere((call) => call.method == 'zonedSchedule');
    expect(lastCancel, lessThan(firstSchedule));
  });

  test('reminders use exact alarms only when Android allows them', () async {
    final at = DateTime.now().add(const Duration(days: 1));

    await NotificationService.instance.apply([reminder(101, at)]);
    expect(
      scheduleModeOf(calls.lastWhere((c) => c.method == 'zonedSchedule')),
      'inexactAllowWhileIdle',
    );

    exactAllowed = true;
    await NotificationService.instance.apply([reminder(101, at)]);
    expect(
      scheduleModeOf(calls.lastWhere((c) => c.method == 'zonedSchedule')),
      'exactAllowWhileIdle',
    );
  });

  test('two updates in quick succession run in order, so the newer plan wins', () async {
    final now = DateTime.now();
    final older = NotificationService.instance.apply([
      reminder(100, now.add(const Duration(hours: 2))),
      reminder(101, now.add(const Duration(days: 1))),
    ]);
    final newer = NotificationService.instance.apply([
      reminder(101, now.add(const Duration(days: 1))),
    ]);
    await Future.wait([older, newer]);

    // The newer plan dropped reminder 100, so after its cancels nothing may
    // schedule 100 again.
    final newerStart =
        calls.lastIndexWhere((c) => c.method == 'cancel') - ReminderPlanner.allIds.length + 1;
    final afterNewer = [
      for (final call in calls.skip(newerStart))
        if (call.method == 'zonedSchedule') (call.arguments as Map)['id'] as int,
    ];
    expect(afterNewer, [101]);
  });

  test('signing out cancels every reminder', () async {
    await NotificationService.instance.cancelAll();

    expect(calls.where((c) => c.method == 'cancel').length, ReminderPlanner.allIds.length);
    expect(scheduledIds(), isEmpty);
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/notification_service.dart';
import '../../domain/services/reminder_planner.dart';
import '../../providers/settings_providers.dart';
import '../../providers/streak_providers.dart';

/// Keeps the reminders scheduled on the phone in step with the app.
///
/// Whenever the streak, the reminder time or the started issue changes, the
/// plan is rebuilt and the phone's schedule replaced. Shipping today cancels
/// tonight's reminder; signing out cancels all of them.
class ReminderSync extends ConsumerStatefulWidget {
  const ReminderSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ReminderSync> createState() => _ReminderSyncState();
}

class _ReminderSyncState extends ConsumerState<ReminderSync> with WidgetsBindingObserver {
  List<PlannedReminder>? _applied;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual<List<PlannedReminder>?>(
      reminderPlanProvider,
      (_, plan) => _apply(plan),
      fireImmediately: true,
    );
    // Reminders are scheduled as exact or inexact alarms depending on this,
    // so reschedule the same plan when the user allows or revokes it.
    ref.listenManual<bool>(settingsProvider.select((s) => s.exactTiming), (_, _) {
      _applied = null;
      _apply(ref.read(reminderPlanProvider));
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A new day may have started while the app was in the background, and
    // the user may have changed notification settings in Android.
    ref.invalidate(reminderPlanProvider);
    ref.read(settingsProvider.notifier).checkSystemPermission();
  }

  void _apply(List<PlannedReminder>? plan) {
    if (plan == null || listEquals(plan, _applied)) return;
    _applied = plan;
    NotificationService.instance.apply(plan);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

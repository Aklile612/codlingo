import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../data/services/notification_service.dart';

class SettingsState {
  final bool loaded;
  final bool remindersEnabled;

  /// Minutes after midnight, local time.
  final int reminderMinutes;

  /// Reminders are on in Codlingo but notifications are off in Android.
  final bool blockedBySystem;

  /// Android lets reminders fire at the exact minute. When false, Android 12
  /// and later may deliver them up to an hour late.
  final bool exactTiming;

  const SettingsState({
    this.loaded = false,
    this.remindersEnabled = false,
    this.reminderMinutes = AppConstants.defaultReminderMinutes,
    this.blockedBySystem = false,
    this.exactTiming = true,
  });

  int get reminderHour => reminderMinutes ~/ 60;
  int get reminderMinute => reminderMinutes % 60;

  SettingsState copyWith({
    bool? remindersEnabled,
    int? reminderMinutes,
    bool? blockedBySystem,
    bool? exactTiming,
  }) {
    return SettingsState(
      loaded: true,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      blockedBySystem: blockedBySystem ?? this.blockedBySystem,
      exactTiming: exactTiming ?? this.exactTiming,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(const SettingsState()) {
    _loading = _load();
  }

  final _notifications = NotificationService.instance;
  late final Future<void> _loading;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(AppConstants.keyRemindersEnabled) ?? false;
    state = SettingsState(
      loaded: true,
      remindersEnabled: enabled,
      reminderMinutes:
          prefs.getInt(AppConstants.keyReminderMinutes) ?? AppConstants.defaultReminderMinutes,
    );
    await checkSystemPermission();
  }

  /// Notices if the user turned notifications or exact alarms off in Android
  /// settings.
  Future<void> checkSystemPermission() async {
    if (!state.remindersEnabled) return;
    final allowed = await _notifications.areEnabled();
    final exact = await _notifications.canScheduleExact();
    state = state.copyWith(blockedBySystem: !allowed, exactTiming: exact);
  }

  /// Sends the user to Android's "Alarms & reminders" page so reminders
  /// arrive at the minute they picked.
  Future<void> allowExactTiming() async {
    final exact = await _notifications.requestExact();
    state = state.copyWith(exactTiming: exact);
  }

  /// Asks for notification permission the first time someone signs in, so
  /// reminders work without a trip to Settings.
  Future<void> askOnce() async {
    await _loading;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(AppConstants.keyAskedNotifications) ?? false) return;
    await prefs.setBool(AppConstants.keyAskedNotifications, true);
    final allowed = await _notifications.requestPermission();
    await prefs.setBool(AppConstants.keyRemindersEnabled, allowed);
    state = state.copyWith(
      remindersEnabled: allowed,
      blockedBySystem: false,
      exactTiming: await _notifications.canScheduleExact(),
    );
  }

  /// Returns a message to show if reminders couldn't be turned on.
  Future<String?> setRemindersEnabled(bool enabled) async {
    await _loading;
    final prefs = await SharedPreferences.getInstance();
    if (!enabled) {
      await prefs.setBool(AppConstants.keyRemindersEnabled, false);
      await _notifications.cancelAll();
      state = state.copyWith(remindersEnabled: false, blockedBySystem: false);
      return null;
    }
    final allowed = await _notifications.requestPermission();
    if (!allowed) {
      return 'Notifications are off for Codlingo. Turn them on in your phone settings, '
          'under Apps, Codlingo, Notifications.';
    }
    await prefs.setBool(AppConstants.keyRemindersEnabled, true);
    state = state.copyWith(
      remindersEnabled: true,
      blockedBySystem: false,
      exactTiming: await _notifications.canScheduleExact(),
    );
    return null;
  }

  Future<void> setReminderTime(int hour, int minute) async {
    await _loading;
    final minutes = hour * 60 + minute;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.keyReminderMinutes, minutes);
    state = state.copyWith(reminderMinutes: minutes);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier();
});

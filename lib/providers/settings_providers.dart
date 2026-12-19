import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import 'auth_providers.dart';

class SettingsState {
  final bool notificationsEnabled;
  final bool isUpdating;

  const SettingsState({this.notificationsEnabled = true, this.isUpdating = false});
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier(this._ref) : super(const SettingsState()) {
    _load();
  }

  final Ref _ref;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = SettingsState(
      notificationsEnabled: prefs.getBool(AppConstants.keyNotificationsEnabled) ?? true,
    );
  }

  /// Turns streak reminders on or off. Returns a message for the user.
  Future<String> setNotifications(bool enabled) async {
    state = SettingsState(notificationsEnabled: enabled, isUpdating: true);
    final auth = _ref.read(authProvider.notifier);
    var effective = enabled;
    String message;

    if (enabled) {
      final ok = await auth.enablePush();
      if (ok) {
        message = "Reminders on. You'll hear from us if your streak is at risk.";
      } else {
        effective = false;
        message =
            'Notifications are blocked for Codlingo. Allow them in system settings, then try again.';
      }
    } else {
      await auth.disablePush();
      message = 'Reminders off.';
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyNotificationsEnabled, effective);
    state = SettingsState(notificationsEnabled: effective);
    return message;
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier(ref);
});

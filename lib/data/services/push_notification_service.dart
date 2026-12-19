import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Firebase Cloud Messaging: permission, device token, and taps.
class PushNotificationService {
  PushNotificationService({this.onForegroundMessage, this.onOpenRoute});

  /// Shows a message that arrived while the app was open.
  final void Function(String title, String body)? onForegroundMessage;

  /// Navigates when the user taps a notification. The backend sends a
  /// `route` such as `/home` or `/quests` in the message data.
  final void Function(String route)? onOpenRoute;

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  static bool get isAvailable => Firebase.apps.isNotEmpty;

  /// Asks for permission and returns the device token, or null if the user
  /// said no or Firebase isn't set up on this platform.
  Future<String?> initialize() async {
    if (!isAvailable) return null;
    final messaging = FirebaseMessaging.instance;

    final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('Push notifications: permission denied');
      return null;
    }

    await dispose();
    _subscriptions
      ..add(FirebaseMessaging.onMessage.listen(_handleForeground))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(_handleOpened));

    final initial = await messaging.getInitialMessage();
    if (initial != null) _handleOpened(initial);

    return messaging.getToken();
  }

  Stream<String> get onTokenRefresh =>
      isAvailable ? FirebaseMessaging.instance.onTokenRefresh : const Stream<String>.empty();

  Future<void> deleteToken() async {
    if (!isAvailable) return;
    await FirebaseMessaging.instance.deleteToken();
  }

  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
  }

  void _handleForeground(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    onForegroundMessage?.call(notification.title ?? '', notification.body ?? '');
  }

  void _handleOpened(RemoteMessage message) {
    final route = message.data['route'];
    if (route is String && route.startsWith('/')) onOpenRoute?.call(route);
  }
}

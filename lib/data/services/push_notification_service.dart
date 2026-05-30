import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Handles Firebase Cloud Messaging: permissions, token lifecycle,
/// and foreground/background message callbacks.
class PushNotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// The latest FCM device token (null until [initialize] completes).
  String? deviceToken;

  /// Set up FCM: request permissions → get token → listen for refreshes.
  /// Returns the initial device token (or null if permission denied).
  Future<String?> initialize() async {
    // 1. Request notification permission (shows the OS dialog on first launch)
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('🔕 Push notification permission denied');
      return null;
    }

    debugPrint('🔔 Push permission: ${settings.authorizationStatus}');

    // 2. Grab the current FCM device token
    deviceToken = await _messaging.getToken();
    debugPrint('🔔 FCM Token: $deviceToken');

    // 3. Listen for token refreshes (happens when app is reinstalled,
    //    user clears data, or Google rotates the token).
    _messaging.onTokenRefresh.listen((newToken) {
      debugPrint('🔔 FCM Token refreshed: $newToken');
      deviceToken = newToken;
      // The caller should re-upload this to the backend.
      // We expose the stream via [onTokenRefresh] below.
    });

    // 4. Handle *foreground* messages (app open & visible)
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // 5. Handle when user taps a notification that opened the app from background
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    return deviceToken;
  }

  /// Stream that emits whenever Google rotates the FCM token.
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  // ── Handlers ─────────────────────────────────────────────

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('🔔 Foreground push: ${message.notification?.title} — ${message.notification?.body}');
    // In the future we can show an in-app banner or snackbar here.
  }

  void _handleNotificationTap(RemoteMessage message) {
    debugPrint('🔔 Notification tapped: ${message.data}');
    // In the future we can deep-link to specific screens (e.g. quests).
  }
}
// codelingo-177

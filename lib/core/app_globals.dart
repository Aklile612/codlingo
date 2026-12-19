import 'package:flutter/material.dart';

/// A messenger for snackbars that code outside the widget tree, such as
/// providers, can reach.
class AppGlobals {
  AppGlobals._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

  static void showMessage(String message) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

import 'package:flutter/material.dart';

/// App-wide handles that code outside the widget tree (push handlers,
/// providers) needs: a messenger for snackbars and a way to navigate.
class AppGlobals {
  AppGlobals._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// Set by main.dart once the router exists.
  static void Function(String route)? openRoute;

  static void showMessage(String message) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

import 'package:flutter/material.dart';

abstract final class SessionExpiryHandler {
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();
  static bool _redirecting = false;

  static void redirectToLogin() {
    WidgetsFlutterBinding.ensureInitialized();
    final navigator = navigatorKey.currentState;
    if (navigator == null || _redirecting) return;
    _redirecting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _redirecting = false);
    navigator.pushNamedAndRemoveUntil('/login', (_) => false);
    messengerKey.currentState?.showSnackBar(
      const SnackBar(
        content: Text('Sesi telah berakhir. Silakan masuk kembali.'),
      ),
    );
  }
}

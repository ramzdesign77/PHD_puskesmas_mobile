import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:klinik_sanitasi_mobile/services/session_expiry_handler.dart';

void main() {
  testWidgets('expired sessions return to login with a friendly message', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: SessionExpiryHandler.navigatorKey,
        scaffoldMessengerKey: SessionExpiryHandler.messengerKey,
        home: const Scaffold(body: Text('Protected page')),
        routes: {'/login': (_) => const Scaffold(body: Text('Masuk ke Akun'))},
      ),
    );

    SessionExpiryHandler.redirectToLogin();
    await tester.pumpAndSettle();

    expect(find.text('Masuk ke Akun'), findsOneWidget);
    expect(
      find.text('Sesi telah berakhir. Silakan masuk kembali.'),
      findsOneWidget,
    );
  });
}

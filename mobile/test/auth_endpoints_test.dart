import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/constants/api_endpoints.dart';
import 'package:findit/screens/auth/auth_screen.dart';

void main() {
  group('ApiEndpoints', () {
    tearDown(() {
      ApiEndpoints.setCustomBaseUrl(null);
    });

    test('setCustomBaseUrl normalizes host and updates endpoint getters', () {
      ApiEndpoints.setCustomBaseUrl('192.168.1.25:8000/');
      expect(ApiEndpoints.hasCustomBaseUrl, isTrue);
      expect(ApiEndpoints.baseUrl, 'http://192.168.1.25:8000/api');
      expect(ApiEndpoints.login, 'http://192.168.1.25:8000/api/login');
      expect(ApiEndpoints.register, 'http://192.168.1.25:8000/api/register');

      ApiEndpoints.setCustomBaseUrl(null);
      expect(ApiEndpoints.hasCustomBaseUrl, isFalse);
      expect(ApiEndpoints.login, '${ApiEndpoints.defaultBaseUrl}/login');
    });
  });

  group('AuthScreen', () {
    testWidgets('validates login and register fields cleanly', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AuthScreen()));

      expect(find.text('Selamat Datang!'), findsOneWidget);
      expect(find.text('Login'), findsWidgets);

      // Tap Login with empty inputs -> shows validation popup
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();
      expect(
        find.text('Harap isi email dan password terlebih dahulu.'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 5));

      // Switch to Register tab via footer link 'Daftar'
      await tester.tap(find.text('Daftar'));
      await tester.pump();
      expect(find.text('Buat Akun Baru'), findsOneWidget);
      expect(find.text('Nama Lengkap'), findsOneWidget);

      // Tap Daftar with empty name -> shows name validation popup
      await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
      await tester.pump();
      expect(find.text('Harap isi nama lengkap Anda.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('disposing AuthScreen with active error overlay does not throw', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pump();
      expect(
        find.text('Harap isi email dan password terlebih dahulu.'),
        findsOneWidget,
      );

      // Replace tree immediately while overlay is still active
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}

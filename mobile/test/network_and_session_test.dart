import 'dart:async';
import 'dart:convert';

import 'package:findit/core/constants/api_endpoints.dart';
import 'package:findit/core/network/api_service.dart';
import 'package:findit/core/network/session_client.dart';
import 'package:findit/core/network/session_store.dart';
import 'package:findit/screens/auth/auth_screen.dart';
import 'package:findit/screens/search/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiEndpoints.setCustomBaseUrl('https://campus.example/api');
  });

  tearDown(() async {
    ApiEndpoints.setCustomBaseUrl(null);
    await ApiService().clearLocalSession();
    ApiService().useClientForTesting(http.Client());
  });

  test('401 and inactive sessions expire; policy 403 and unauthenticated requests do not', () async {
    var expired = 0;
    var status = 401;
    var body = '{}';
    final client = SessionClient(
      inner: MockClient((_) async => http.Response(body, status)),
      onExpired: (_) async {
        expired++;
      },
    );
    await client.get(Uri.parse(ApiEndpoints.items));
    expect(expired, 0);
    final headers = {'Authorization': 'Bearer test'};
    await client.get(Uri.parse(ApiEndpoints.items), headers: headers);
    expect(expired, 1);
    status = 403;
    await client.get(Uri.parse(ApiEndpoints.items), headers: headers);
    expect(expired, 1);
    body = '{"code":"account_inactive"}';
    final upload = http.MultipartRequest('POST', Uri.parse(ApiEndpoints.items))
      ..headers.addAll(headers);
    final response = await client.send(upload);
    expect(expired, 2);
    expect(await response.stream.bytesToString(), body);
    client.close();
  });

  test('legacy token migrates to secure storage and plaintext preferences are removed', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'legacy-token',
      'current_user': jsonEncode({
        'id': 1,
        'name': 'Test',
        'email': 'test@example.com',
      }),
    });
    final store = SessionStore();
    expect((await store.read())?['token'], 'legacy-token');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('auth_token'), false);
    expect(prefs.containsKey('current_user'), false);
    expect((await SessionStore().read())?['token'], 'legacy-token');
    await store.clear();
    expect(await store.read(), isNull);
  });

  test('invalid endpoint credentials and query parameters are rejected', () {
    expect(
      () => ApiEndpoints.setCustomBaseUrl('https://user:secret@campus.example'),
      throwsFormatException,
    );
    expect(
      () =>
          ApiEndpoints.setCustomBaseUrl('https://campus.example?token=secret'),
      throwsFormatException,
    );
  });

  test(
    'category ID 1 is sent and pagination failures expose an error',
    () async {
      final api = ApiService();
      api.useClientForTesting(
        MockClient((request) async {
          expect(request.url.queryParameters['category_id'], '1');
          return http.Response('{"message":"Server sibuk"}', 503);
        }),
      );
      final result = await api.getItemsPaged(categoryId: 1);
      expect(result.success, false);
      expect(result.error, 'Server sibuk');
    },
  );

  test(
    'a delayed 401 from an older token cannot clear a newer login',
    () async {
      final staleResponse = Completer<http.Response>();
      final requested = Completer<void>();
      var logins = 0;
      final api = ApiService();
      api.useClientForTesting(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            logins++;
            return http.Response(
              jsonEncode({
                'data': {
                  'token': 'token-$logins',
                  'user': {
                    'id': 1,
                    'name': 'Test',
                    'email': 'test@example.com',
                    'role': 'user',
                  },
                },
              }),
              200,
            );
          }
          requested.complete();
          return staleResponse.future;
        }),
      );
      expect(await api.login('test@example.com', 'Password123'), true);
      final pending = api.getNotificationsPage();
      await requested.future;
      expect(await api.login('test@example.com', 'Password123'), true);
      staleResponse.complete(
        http.Response('{"message":"Unauthenticated"}', 401),
      );
      await pending;
      expect(api.token, 'token-2');
      expect(api.sessionExpired.value, false);
    },
  );

  testWidgets('login transmits password spaces unchanged', (tester) async {
    String? sentPassword;
    ApiService().useClientForTesting(
      MockClient((request) async {
        sentPassword = (jsonDecode(request.body) as Map)['password'] as String;
        return http.Response('{"message":"Email atau password salah"}', 422);
      }),
    );
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.enterText(find.byType(TextField).at(0), 'user@example.com');
    await tester.enterText(find.byType(TextField).at(1), ' Password123 ');
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pump();
    await tester.pump();
    expect(sentPassword, ' Password123 ');
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();
  });

  http.Response page(String title, {int number = 1, int last = 1}) =>
      http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'current_page': number,
            'last_page': last,
            'data': [
              {
                'id': number,
                'title': title,
                'type': 'hilang',
                'status': 'aktif',
                'image_url': '',
              },
            ],
          },
        }),
        200,
      );

  http.Response master(http.Request request) => http.Response(
    jsonEncode({
      'data': request.url.path.endsWith('categories')
          ? [
              {'id': 1, 'name': 'Elektronik', 'slug': 'elektronik'},
            ]
          : [
              {'id': 1, 'name': 'Perpustakaan'},
            ],
    }),
    200,
  );

  Future<void> pumpNetwork(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('older search response cannot overwrite the latest filter', (
    tester,
  ) async {
    final pending = <Completer<http.Response>>[];
    ApiService().useClientForTesting(
      MockClient((request) {
        if (!request.url.path.endsWith('/items')) {
          return Future.value(master(request));
        }
        if (pending.isEmpty) {
          pending.add(Completer<http.Response>()..complete(page('Awal')));
          return pending.first.future;
        }
        final result = Completer<http.Response>();
        pending.add(result);
        return result.future;
      }),
    );
    await tester.pumpWidget(const MaterialApp(home: SearchScreen()));
    await pumpNetwork(tester);
    await tester.tap(find.text('Ditemukan').first);
    await pumpNetwork(tester);
    await tester.tap(find.text('Hilang').first);
    await pumpNetwork(tester);
    expect(pending.length, 3);
    pending[2].complete(page('Hasil terbaru'));
    await pumpNetwork(tester);
    pending[1].complete(page('Hasil usang'));
    await pumpNetwork(tester);
    expect(find.text('Hasil terbaru'), findsOneWidget);
    expect(find.text('Hasil usang'), findsNothing);
  });

  testWidgets(
    'failed load-more preserves loaded items and retries the same page',
    (tester) async {
      var secondPageAttempts = 0;
      ApiService().useClientForTesting(
        MockClient((request) async {
          if (!request.url.path.endsWith('/items')) return master(request);
          if (request.url.queryParameters['page'] == '2') {
            secondPageAttempts++;
            return secondPageAttempts == 1
                ? http.Response('{"message":"Server sibuk"}', 503)
                : page('Halaman kedua', number: 2, last: 2);
          }
          return page('Halaman pertama', last: 2);
        }),
      );
      await tester.pumpWidget(const MaterialApp(home: SearchScreen()));
      await pumpNetwork(tester);
      await tester.tap(find.text('Muat Lebih Banyak'));
      await pumpNetwork(tester);
      expect(find.text('Halaman pertama'), findsOneWidget);
      await tester.tap(find.text('Server sibuk'));
      await pumpNetwork(tester);
      expect(secondPageAttempts, 2);
      expect(find.text('Halaman kedua'), findsOneWidget);
    },
  );
}

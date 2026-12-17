import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/models/item_model.dart';
import 'package:findit/models/notification_model.dart';
import 'package:findit/screens/detail/detail_screen.dart';
import 'package:findit/screens/profile/profile_screen.dart';

void main() {
  group('ProfileScreen, NotificationModel & Item Delete Button', () {
    testWidgets('ProfileScreen displays Edit Profil and Ubah Password menus', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await tester.pump();

      expect(find.text('Edit Profil & Nomor WhatsApp'), findsOneWidget);
      expect(find.text('Ubah Password'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
    });

    testWidgets('DetailScreen shows Hapus Laporan icon when canDelete is true', (
      WidgetTester tester,
    ) async {
      final item = ItemModel(
        id: 777,
        title: 'Kunci Motor',
        type: 'hilang',
        status: 'aktif',
        imageUrl: 'https://example.com/key.jpg',
        isMyItem: true,
        canManage: true,
        canDelete: true,
      );

      await tester.pumpWidget(MaterialApp(home: DetailScreen(item: item)));
      await tester.pump();

      expect(find.byTooltip('Hapus Laporan'), findsOneWidget);
      expect(find.byTooltip('Edit Laporan'), findsOneWidget);
    });

    test('NotificationModel copyWith marks notification as read', () {
      final notif = NotificationModel(
        id: 1,
        title: 'Klaim Masuk',
        message: 'Ada pengajuan baru.',
        type: 'claim_status',
        isRead: false,
        timeAgo: '1m lalu',
      );
      expect(notif.isRead, isFalse);
      final readNotif = notif.copyWith(isRead: true);
      expect(readNotif.isRead, isTrue);
      expect(readNotif.title, 'Klaim Masuk');
    });

    testWidgets('Dismissing Profile modal sheet while TextField is focused does not throw', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
      await tester.pump();

      await tester.tap(find.text('Ubah Password'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();

      // Tap outside modal sheet barrier to dismiss
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/utils/whatsapp_launcher.dart';
import 'package:findit/models/claim_model.dart';
import 'package:findit/models/found_report_model.dart';
import 'package:findit/models/item_model.dart';
import 'package:findit/screens/detail/detail_screen.dart';

void main() {
  ItemModel baseFoundItem({
    bool isMyItem = false,
    bool canManage = false,
    bool canClose = false,
    String status = 'aktif',
    ClaimModel? myClaim,
    List<ClaimModel> claims = const [],
  }) {
    return ItemModel(
      id: 999,
      title: 'Headphone Sony',
      type: 'ditemukan',
      status: status,
      locationName: 'Gedung A',
      categoryName: 'Elektronik',
      dateFormatted: '20 Okt 2026',
      imageUrl: 'https://example.com/headphone.jpg',
      reporterName: 'Nadia Putri',
      isMyItem: isMyItem,
      canManage: canManage,
      canClose: canClose,
      myClaim: myClaim,
      claims: claims,
    );
  }

  ItemModel baseLostItem({
    bool canManage = false,
    String status = 'aktif',
    FoundReportModel? myFoundReport,
    List<FoundReportModel> foundReports = const [],
  }) {
    return ItemModel(
      id: 998,
      title: 'Dompet Hitam',
      type: 'hilang',
      status: status,
      locationName: 'Perpustakaan',
      categoryName: 'Aksesoris',
      dateFormatted: '20 Okt 2026',
      imageUrl: 'https://example.com/wallet.jpg',
      reporterName: 'Zella Aurelia',
      canManage: canManage,
      myFoundReport: myFoundReport,
      foundReports: foundReports,
    );
  }

  group('Alur Klaim & Temuan Barang Kampus', () {
    testWidgets(
      'Barang ditemukan: Ajukan Klaim tanpa tombol WA sebelum disetujui',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(home: DetailScreen(item: baseFoundItem())),
        );
        await tester.pump();

        expect(find.text('Ajukan Klaim'), findsOneWidget);
        expect(find.text('Hubungi via WhatsApp (Serah Terima)'), findsNothing);
      },
    );

    testWidgets('Klaim menunggu menampilkan tombol batal tanpa tombol WA', (
      WidgetTester tester,
    ) async {
      final item = baseFoundItem(
        myClaim: const ClaimModel(
          id: 1,
          itemId: 999,
          status: 'menunggu',
          proofDescription: 'Ada stiker Sony di sisi kanan',
        ),
      );

      await tester.pumpWidget(MaterialApp(home: DetailScreen(item: item)));
      await tester.pump();

      expect(find.text('Menunggu Verifikasi Pelapor'), findsOneWidget);
      expect(find.text('Batalkan Klaim'), findsOneWidget);
      expect(find.text('Hubungi via WhatsApp (Serah Terima)'), findsNothing);
    });

    testWidgets('Klaim disetujui memunculkan tombol WhatsApp serah terima', (
      WidgetTester tester,
    ) async {
      final item = baseFoundItem(
        status: 'terverifikasi',
        myClaim: const ClaimModel(
          id: 1,
          itemId: 999,
          status: 'disetujui',
          proofDescription: 'Ada stiker Sony di sisi kanan',
          reporterPhone: '081298765432',
          reporterName: 'Nadia Putri',
        ),
      );

      await tester.pumpWidget(MaterialApp(home: DetailScreen(item: item)));
      await tester.pump();

      expect(find.text('Klaim Anda Disetujui!'), findsOneWidget);
      expect(find.text('Hubungi via WhatsApp (Serah Terima)'), findsOneWidget);
    });

    testWidgets(
      'Barang hilang: tombol Saya Menemukan Barang Ini & konfirmasi pemilik',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: DetailScreen(
              key: const ValueKey('lost_item'),
              item: baseLostItem(),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Saya Menemukan Barang Ini'), findsOneWidget);
        expect(find.text('Hubungi Pemilik via WhatsApp'), findsNothing);

        final verifiedLost = baseLostItem(
          status: 'terverifikasi',
          myFoundReport: const FoundReportModel(
            id: 22,
            itemId: 998,
            foundLocation: 'Pos Satpam',
            description: 'Ada flazz biru di dalamnya',
            status: 'disetujui',
            reporterPhone: '081234567890',
            reporterName: 'Zella Aurelia',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: DetailScreen(
              key: const ValueKey('verified_lost'),
              item: verifiedLost,
            ),
          ),
        );
        await tester.pump();

        expect(
          find.text('Temuan Dikonfirmasi Pembuat Laporan!'),
          findsOneWidget,
        );
        expect(find.text('Hubungi Pemilik via WhatsApp'), findsOneWidget);
      },
    );

    testWidgets(
      'Penanggung jawab dapat memeriksa bukti dan belum dapat menutup laporan aktif',
      (WidgetTester tester) async {
        final handlerItem = baseFoundItem(
          isMyItem: true,
          canManage: true,
          claims: const [
            ClaimModel(
              id: 10,
              itemId: 999,
              status: 'menunggu',
              canDecide: true,
              proofDescription: 'Serial number 8891',
              claimantName: 'Budi Santoso',
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(home: DetailScreen(item: handlerItem)),
        );
        await tester.pump();

        expect(find.text('Bukti Klaim Masuk'), findsOneWidget);
        expect(find.text('Serial number 8891'), findsOneWidget);
        expect(find.text('Setujui Klaim'), findsOneWidget);
        expect(find.text('Tolak'), findsOneWidget);
        expect(
          find.text('Tutup Laporan (Barang Sudah Diserahkan)'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Laporan terverifikasi menampilkan tombol tutup setelah API mengizinkan',
      (WidgetTester tester) async {
        final item = baseFoundItem(
          canManage: true,
          canClose: true,
          status: 'terverifikasi',
          claims: const [
            ClaimModel(
              id: 10,
              status: 'disetujui',
              proofDescription: 'Serial 8891',
            ),
          ],
        );
        await tester.pumpWidget(MaterialApp(home: DetailScreen(item: item)));
        await tester.pump();
        expect(
          find.text('Tutup Laporan (Barang Sudah Diserahkan)'),
          findsOneWidget,
        );
        expect(find.text('Setujui Klaim'), findsNothing);
        expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
      },
    );

    testWidgets(
      'Petugas dengan klaim sendiri hanya dapat membatalkan pengajuan',
      (WidgetTester tester) async {
        final item = baseFoundItem(
          canManage: true,
          claims: const [
            ClaimModel(
              id: 10,
              status: 'menunggu',
              proofDescription: 'Klaim saya',
              canCancel: true,
            ),
          ],
        );
        await tester.pumpWidget(MaterialApp(home: DetailScreen(item: item)));
        await tester.pump();
        expect(find.text('Setujui Klaim'), findsNothing);
        expect(find.text('Tolak'), findsNothing);
        expect(find.text('Batalkan Klaim Saya'), findsOneWidget);
      },
    );

    testWidgets(
      'Petugas dengan temuan sendiri tidak dapat menyetujui atau menolak',
      (WidgetTester tester) async {
        final item = baseLostItem(
          canManage: true,
          foundReports: const [
            FoundReportModel(
              id: 10,
              status: 'menunggu',
              foundLocation: 'Pos Satpam',
              description: 'Temuan saya',
              canCancel: true,
            ),
          ],
        );
        await tester.pumpWidget(MaterialApp(home: DetailScreen(item: item)));
        await tester.pump();
        expect(find.text('Tolak'), findsNothing);
        expect(find.text('Batalkan Temuan Saya'), findsOneWidget);
        expect(
          find.text('Tutup Laporan (Barang Sudah Diserahkan)'),
          findsNothing,
        );
      },
    );

    test(
      'Izin tindakan berasal dari API dan tetap aman jika kolom tidak tersedia',
      () {
        final legacy = ItemModel.fromJson({'id': 1, 'is_my_item': true});
        expect(legacy.canDelete, isFalse);
        expect(legacy.canClose, isFalse);
        final item = ItemModel.fromJson({
          'id': 1,
          'status': 'terverifikasi',
          'can_close': true,
          'can_delete': false,
        });
        expect(item.copyWith(title: 'Baru').canClose, isTrue);
        expect(item.canDelete, isFalse);
        expect(ClaimModel.fromJson({'id': 2}).canDecide, isFalse);
        expect(FoundReportModel.fromJson({'id': 3}).canDecide, isFalse);
        expect(
          ClaimModel.fromJson({'id': 2, 'can_decide': true}).canDecide,
          isTrue,
        );
        expect(
          FoundReportModel.fromJson({'id': 3, 'can_cancel': true}).canCancel,
          isTrue,
        );
      },
    );

    test('WhatsApp helper rejects empty phone and differentiates claim vs found report draft', () {
      expect(normalizeWhatsAppNumber(null), isNull);
      expect(normalizeWhatsAppNumber('   '), isNull);
      expect(normalizeWhatsAppNumber('081234567890'), '6281234567890');

      final foundDraft = buildWhatsAppDraft(
        recipientName: 'Nadia',
        itemTitle: 'Dompet Hitam',
        isFoundReport: true,
      );
      expect(foundDraft.contains('laporan temuan'), isTrue);
      expect(foundDraft.contains('klaim'), isFalse);
    });

    testWidgets('DetailScreen shows assigned officer name when entrusted', (
      WidgetTester tester,
    ) async {
      final entrustedItem = ItemModel(
        id: 997,
        title: 'Laptop Asus',
        type: 'ditemukan',
        status: 'aktif',
        imageUrl: 'https://example.com/laptop.jpg',
        reporterName: 'Zella Aurelia',
        assignedOfficerName: 'Petugas Kampus',
        isEntrusted: true,
      );

      await tester.pumpWidget(
        MaterialApp(home: DetailScreen(item: entrustedItem)),
      );
      await tester.pump();

      expect(find.text('Petugas Penanggung Jawab'), findsOneWidget);
      expect(find.text('Petugas Kampus'), findsOneWidget);
      expect(find.text('Pelapor awal: Zella Aurelia'), findsOneWidget);
    });

    testWidgets(
      'Dismissing Claim modal sheet while TextField is focused does not throw',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(home: DetailScreen(item: baseFoundItem())),
        );
        await tester.pump();

        await tester.tap(find.text('Ajukan Klaim'));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(TextField).first);
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:findit/core/constants/app_colors.dart';
import 'package:findit/screens/home/home_screen.dart';
import 'package:findit/screens/main_navigation_screen.dart';

void main() {
  group('Beranda CTA, SafeArea Navigasi, Palet Warna, & Multi-Ukuran Layar', () {
    testWidgets('Banner CTA seimbang membuka pilihan Barang Hilang & Ditemukan', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pump();

      expect(find.text('Kehilangan atau menemukan barang?'), findsOneWidget);
      expect(
        find.text('Cari barangmu atau bantu pemilik menemukan barangnya.'),
        findsOneWidget,
      );
      expect(find.text('Laporkan Barang'), findsOneWidget);

      await tester.tap(find.text('Laporkan Barang'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Jenis Laporan'), findsOneWidget);
      expect(find.text('Barang Hilang'), findsWidgets);
      expect(find.text('Barang Ditemukan'), findsWidgets);
    });

    testWidgets('Palet warna konsisten dengan kontras yang disarankan', (
      WidgetTester tester,
    ) async {
      expect(AppColors.primary, const Color(0xFF26796F));
      expect(AppColors.bannerBg, const Color(0xFFE6F5F1));
      expect(AppColors.textPrimary, const Color(0xFF17232B));
      expect(AppColors.tagHilang, const Color(0xFFB42338));
      expect(AppColors.tagHilangBg, const Color(0xFFFDEBEC));
      expect(AppColors.tagDitemukan, const Color(0xFF166B53));
      expect(AppColors.tagDitemukanBg, const Color(0xFFDFF4E9));
    });

    testWidgets('SafeArea navigasi bawah dan layout aman di layar kecil (320x568) + 1.5x text', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 568),
              padding: EdgeInsets.only(top: 20, bottom: 16),
              viewPadding: EdgeInsets.only(top: 20, bottom: 16),
              textScaler: TextScaler.linear(1.5),
            ),
            child: const MainNavigationScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Buat Laporan'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SafeArea navigasi bawah & iPhone Home Indicator (390x844) + 1.6x text', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 47, bottom: 34),
              viewPadding: EdgeInsets.only(top: 47, bottom: 34),
              textScaler: TextScaler.linear(1.6),
            ),
            child: const MainNavigationScreen(),
          ),
        ),
      );
      await tester.pump();

      // Pastikan label BottomNavigationBar berjarak aman di atas garis bawah (bottom >= 34 + 12)
      final navFinder = find.byType(BottomNavigationBar);
      final navRect = tester.getRect(navFinder);
      expect(844 - navRect.bottom, greaterThanOrEqualTo(46));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Layar besar (430x932) tetap rapi tanpa overflow', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(430, 932),
              padding: EdgeInsets.only(top: 59, bottom: 34),
              viewPadding: EdgeInsets.only(top: 59, bottom: 34),
              textScaler: TextScaler.linear(1.4),
            ),
            child: const MainNavigationScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });
}

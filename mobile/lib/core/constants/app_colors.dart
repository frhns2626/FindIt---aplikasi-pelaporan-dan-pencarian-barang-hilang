import 'package:flutter/material.dart';

/// AppColors – Palet Teal FindIt (Kontras Tinggi & Konsisten)
class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF26796F);         // Tombol utama & menu aktif
  static const Color primaryDark = Color(0xFF1D5E56);     // Variasi teal gelap
  static const Color primaryLight = Color(0xFFEDF8F5);    // Permukaan lembut teal
  static const Color bannerBg = Color(0xFFE6F5F1);        // Latar banner Beranda
  static const Color accent = Color(0xFFBCE4DA);          // Aksen border & highlight lembut

  // Background & Surface
  static const Color background = Color(0xFFF7FBF9);      // Latar utama aplikasi
  static const Color surface = Colors.white;
  static const Color cardBg = Colors.white;
  static const Color inputBg = Color(0xFFF1F5F4);         // Latar input netral
  static const Color tabTrackBg = Color(0xFFF1F2F6);      // Latar segmented tab

  // Status Badges (Kontras Tinggi WCAG)
  static const Color tagHilang = Color(0xFFB42338);       // Teks badge Hilang
  static const Color tagHilangBg = Color(0xFFFDEBEC);     // Latar badge Hilang
  static const Color tagDitemukan = Color(0xFF166B53);    // Teks badge Ditemukan & Disetujui
  static const Color tagDitemukanBg = Color(0xFFDFF4E9);  // Latar badge Ditemukan & Disetujui
  static const Color tagMenunggu = Color(0xFFB45309);     // Teks badge Menunggu
  static const Color tagMenungguBg = Color(0xFFFEF3C7);   // Latar badge Menunggu
  static const Color tagDitutup = Color(0xFF4B5563);      // Teks badge Ditutup
  static const Color tagDitutupBg = Color(0xFFF3F4F6);    // Latar badge Ditutup

  // Tipografi
  static const Color textPrimary = Color(0xFF17232B);     // Teks utama
  static const Color textSecondary = Color(0xFF52616B);   // Teks sekunder
  static const Color textLight = Color(0xFF7D8B95);       // Placeholder / meta ringan
  static const Color border = Color(0xFFE2E8F0);          // Border 1px
  static const Color borderFocused = Color(0xFF26796F);

  // Status & Utility
  static const Color error = Color(0xFFB42338);
  static const Color success = Color(0xFF166B53);
  static const Color warning = Color(0xFFB45309);
  static const Color info = Color(0xFF0284C7);

  // Aksi Serah Terima WhatsApp
  static const Color whatsapp = Color(0xFF166B53);
  static const Color whatsappBg = Color(0xFFDFF4E9);
  static const Color whatsappBorder = Color(0xFF9FD8BD);
}

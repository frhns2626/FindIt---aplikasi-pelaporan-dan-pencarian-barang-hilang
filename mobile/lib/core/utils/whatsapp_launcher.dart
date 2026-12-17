import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_colors.dart';

String? normalizeWhatsAppNumber(String? phoneNumber) {
  if (phoneNumber == null || phoneNumber.trim().isEmpty) {
    return null;
  }

  var cleaned = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');
  if (cleaned.startsWith('0')) {
    cleaned = '62${cleaned.substring(1)}';
  }
  if (cleaned.length < 8) {
    return null;
  }
  return cleaned;
}

String buildWhatsAppDraft({
  required String recipientName,
  required String itemTitle,
  bool isReporterContactingClaimant = false,
  bool isFoundReport = false,
}) {
  if (isFoundReport) {
    return isReporterContactingClaimant
        ? 'Halo kak $recipientName, laporan temuan Anda untuk barang "$itemTitle" di FindIt sudah saya konfirmasi cocok. Kapan dan di mana kita bisa atur serah terima barangnya?'
        : 'Halo kak $recipientName, laporan temuan saya untuk barang "$itemTitle" di FindIt sudah dikonfirmasi cocok. Kapan dan di mana kita bisa atur serah terima barangnya?';
  }

  return isReporterContactingClaimant
      ? 'Halo kak $recipientName, pengajuan klaim Anda untuk barang "$itemTitle" di FindIt sudah saya setujui. Kapan dan di mana kita bisa atur serah terima barangnya?'
      : 'Halo kak $recipientName, klaim saya untuk barang "$itemTitle" sudah disetujui di FindIt. Kapan dan di mana kita bisa atur serah terima barangnya?';
}

/// Membuka WhatsApp dengan nomor tujuan dan pesan serah terima barang yang sudah diformat.
Future<void> launchWhatsAppHandoff({
  required BuildContext context,
  required String? phoneNumber,
  required String recipientName,
  required String itemTitle,
  bool isReporterContactingClaimant = false,
  bool isFoundReport = false,
}) async {
  final cleaned = normalizeWhatsAppNumber(phoneNumber);
  if (cleaned == null) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nomor WhatsApp $recipientName belum diisi. Minta pihak terkait melengkapi nomor WhatsApp di menu Edit Profil.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
    return;
  }

  final draft = buildWhatsAppDraft(
    recipientName: recipientName,
    itemTitle: itemTitle,
    isReporterContactingClaimant: isReporterContactingClaimant,
    isFoundReport: isFoundReport,
  );

  final waUri = Uri.parse(
    'https://wa.me/$cleaned?text=${Uri.encodeComponent(draft)}',
  );

  try {
    final launched = await launchUrl(
      waUri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('WhatsApp tidak terbuka. Hubungi manual: +$cleaned'),
          backgroundColor: AppColors.textPrimary,
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Nomor WhatsApp serah terima: +$cleaned'),
          backgroundColor: AppColors.textPrimary,
        ),
      );
    }
  }
}

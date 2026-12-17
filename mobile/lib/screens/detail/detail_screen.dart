import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_service.dart';
import '../../core/utils/photo_picker.dart';
import '../../core/utils/whatsapp_launcher.dart';
import '../../models/claim_model.dart';
import '../../models/found_report_model.dart';
import '../../models/item_model.dart';

class DetailScreen extends StatefulWidget {
  final ItemModel item;
  const DetailScreen({super.key, required this.item});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late ItemModel _item;
  int currentImageIndex = 0;
  bool _isRefreshing = false;
  bool _isBusy = false;
  final PageController _pageController = PageController();
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _refreshDetail();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _refreshDetail() async {
    setState(() => _isRefreshing = true);
    final fresh = await ApiService().getItemDetail(_item.id);
    if (mounted) {
      setState(() {
        if (fresh != null) {
          _item = fresh;
        }
        _isRefreshing = false;
      });
    }
  }

  Future<void> _showEditItemDialog() async {
    final saved = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => _EditItemDialog(
        initialTitle: _item.title,
        initialSpecificLocation: _item.specificLocation ?? '',
        initialDescription: _item.description ?? '',
      ),
    );

    if (saved == null || !mounted) return;
    final newTitle = saved['title'] ?? '';
    if (newTitle.isEmpty) return;

    setState(() => _isBusy = true);
    final res = await ApiService().updateItem(
      itemId: _item.id,
      title: newTitle,
      specificLocation: saved['specificLocation'],
      description: saved['description'],
    );
    if (!mounted) return;
    setState(() => _isBusy = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success && res.data != null) {
      setState(() => _item = res.data!);
    }
  }

  Future<void> _confirmAndDeleteItem() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Laporan?'),
        content: const Text(
          'Laporan beserta klaim/informasi temuan di dalamnya akan dihapus permanen. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    final res = await ApiService().deleteItem(_item.id);
    if (!mounted) return;
    setState(() => _isBusy = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _showClaimDialog() async {
    final res = await showModalBottomSheet<ApiActionResult<ClaimModel>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _ClaimSheet(itemId: _item.id, picker: _picker),
    );

    if (res == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success) await _refreshDetail();
  }

  Future<void> _showFoundReportDialog() async {
    final res = await showModalBottomSheet<ApiActionResult<FoundReportModel>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _FoundReportSheet(itemId: _item.id, picker: _picker),
    );

    if (res == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success) await _refreshDetail();
  }

  Future<void> _decideSubmission({
    required bool isClaim,
    required int submissionId,
    required String counterpartyName,
    required String targetStatus,
  }) async {
    final isApprove = targetStatus == 'disetujui';
    final notes = await showDialog<String?>(
      context: context,
      builder: (_) => _DecideSubmissionDialog(
        isApprove: isApprove,
        isClaim: isClaim,
        counterpartyName: counterpartyName,
      ),
    );

    if (notes == null || !mounted) return;

    setState(() => _isBusy = true);
    final res = isClaim
        ? await ApiService().updateClaimStatus(
            claimId: submissionId,
            status: targetStatus,
            notes: notes.isEmpty ? null : notes,
          )
        : await ApiService().updateFoundReportStatus(
            foundReportId: submissionId,
            status: targetStatus,
            notes: notes.isEmpty ? null : notes,
          );

    if (!mounted) return;
    setState(() => _isBusy = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );

    if (res.success) {
      await _refreshDetail();
    }
  }

  Future<void> _cancelMyClaim(int claimId) async {
    setState(() => _isBusy = true);
    final res = await ApiService().cancelClaim(claimId);
    if (!mounted) return;
    setState(() => _isBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success) await _refreshDetail();
  }

  Future<void> _cancelMyFoundReport(int foundReportId) async {
    setState(() => _isBusy = true);
    final res = await ApiService().cancelFoundReport(foundReportId);
    if (!mounted) return;
    setState(() => _isBusy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success) await _refreshDetail();
  }

  Future<void> _closeReportAfterHandover() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tutup Laporan Setelah Serah Terima?'),
        content: const Text(
          'Pastikan barang benar-benar sudah diserahkan kepada pemilik yang sah sebelum menutup laporan ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Belum'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text(
              'Ya, Tutup Laporan',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    final res = await ApiService().closeItem(_item.id);
    if (!mounted) return;
    setState(() => _isBusy = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.success : AppColors.error,
      ),
    );
    if (res.success) await _refreshDetail();
  }

  void _showProtectedImagePreview(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Image.network(
                url,
                headers: ApiService().authHeaders(),
                fit: BoxFit.contain,
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final isHilang = item.type == 'hilang';
    final images = item.images.isNotEmpty ? item.images : [item.imageUrl];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_rounded,
            color: AppColors.textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context, true),
        ),
        actions: [
          if (item.canManage && item.status == 'aktif')
            IconButton(
              icon: const Icon(
                Icons.edit_outlined,
                color: AppColors.textPrimary,
                size: 20,
              ),
              tooltip: 'Edit Laporan',
              onPressed: _isBusy ? null : _showEditItemDialog,
            ),
          if (item.canDelete)
            IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
                size: 20,
              ),
              tooltip: 'Hapus Laporan',
              onPressed: _isBusy ? null : _confirmAndDeleteItem,
            ),
          if (_isRefreshing)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isHilang
                      ? AppColors.tagHilangBg
                      : AppColors.tagDitemukanBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isHilang ? 'Hilang' : 'Ditemukan',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isHilang
                        ? AppColors.tagHilang
                        : AppColors.tagDitemukan,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refreshDetail,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 6),
                      if (item.isFlagged)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'Laporan sedang ditahan untuk moderasi Admin. Persetujuan klaim dan temuan dinonaktifkan.',
                            style: TextStyle(color: AppColors.error),
                          ),
                        ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Stack(
                          children: [
                            SizedBox(
                              height: 240,
                              width: double.infinity,
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: images.length,
                                onPageChanged: (idx) =>
                                    setState(() => currentImageIndex = idx),
                                itemBuilder: (_, index) {
                                  return Image.network(
                                    images[index],
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            Container(
                                              color: AppColors.accent,
                                              child: const Icon(
                                                Icons.inventory_2_outlined,
                                                size: 54,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                  );
                                },
                              ),
                            ),
                            Positioned(
                              bottom: 12,
                              right: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${currentImageIndex + 1}/${images.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildItemStatusBadge(item.status),
                        ],
                      ),
                      if (item.isEntrusted ||
                          item.assignedOfficerName != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.assignedOfficerName != null
                                ? 'Ditangani Petugas: ${item.assignedOfficerName}'
                                : 'Barang Titipan Pos Petugas',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _buildMetaRow(
                        icon: Icons.folder_outlined,
                        label: 'Kategori',
                        value: item.categoryName ?? 'Lainnya',
                      ),
                      const SizedBox(height: 10),
                      _buildMetaRow(
                        icon: Icons.location_on_outlined,
                        label: 'Lokasi',
                        value:
                            item.specificLocation != null &&
                                item.specificLocation!.isNotEmpty
                            ? '${item.locationName ?? 'Kampus'} (${item.specificLocation})'
                            : (item.locationName ?? 'Kampus'),
                      ),
                      const SizedBox(height: 10),
                      _buildMetaRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Tanggal',
                        value: item.incidentDate ?? item.dateFormatted ?? '-',
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Deskripsi',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description ??
                            'Tidak ada deskripsi rinci untuk barang ini.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 22),

                      if (item.canManage)
                        _buildHandlerSection(item)
                      else
                        _buildParticipantSection(item),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),

            if (!item.canManage) _buildParticipantBottomBar(item),
          ],
        ),
      ),
    );
  }

  Widget _buildHandlerSection(ItemModel item) {
    final isHilang = item.type == 'hilang';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.status != 'ditutup') ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  isHilang ? 'Informasi Temuan Masuk' : 'Bukti Klaim Masuk',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${isHilang ? item.foundReports.length : item.claims.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],

        if (!isHilang)
          if (item.claims.isEmpty)
            _buildEmptySubmissionBox('Belum ada pengajuan klaim masuk.')
          else
            for (final claim in item.claims)
              _buildIncomingClaimCard(item, claim)
        else if (item.foundReports.isEmpty)
          _buildEmptySubmissionBox('Belum ada laporan temuan yang masuk.')
        else
          for (final fr in item.foundReports) _buildIncomingFoundCard(item, fr),

        if (item.canClose) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _isBusy ? null : _closeReportAfterHandover,
              icon: const Icon(Icons.task_alt_rounded, size: 17),
              label: const Text(
                'Tutup Laporan (Barang Sudah Diserahkan)',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                side: const BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildParticipantSection(ItemModel item) {
    final isHilang = item.type == 'hilang';
    final myClaim = item.myClaim;
    final myFound = item.myFoundReport;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isHilang && myClaim != null) ...[
          _buildMyClaimStatusCard(myClaim, item),
          const SizedBox(height: 16),
        ],
        if (isHilang && myFound != null) ...[
          _buildMyFoundStatusCard(myFound, item),
          const SizedBox(height: 16),
        ],
        _buildReporterSummaryCard(item),
      ],
    );
  }

  Widget _buildMyClaimStatusCard(ClaimModel myClaim, ItemModel item) {
    final proofPreview = _buildMyProofPreview(myClaim.proofImageUrl);
    if (myClaim.isApproved) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildApprovedHandoffCard(
            title: 'Klaim Anda Disetujui!',
            subtitle: myClaim.notes != null && myClaim.notes!.isNotEmpty
                ? 'Catatan: "${myClaim.notes}"'
                : 'Pelapor/petugas telah memverifikasi bukti Anda. Hubungi via WhatsApp untuk mengatur serah terima barang.',
            buttonLabel: 'Hubungi WhatsApp untuk Serah Terima',
            onWhatsApp: () => launchWhatsAppHandoff(
              context: context,
              phoneNumber: myClaim.reporterPhone ?? item.reporterPhone,
              recipientName:
                  myClaim.reporterName ??
                  item.reporterName ??
                  'Penanggung Jawab',
              itemTitle: item.title,
            ),
          ),
          if (proofPreview != null) ...[
            const SizedBox(height: 10),
            proofPreview,
          ],
        ],
      );
    }

    if (myClaim.isRejected || myClaim.isCancelled) {
      return _buildStatusNoticeCard(
        isError: true,
        title: myClaim.isCancelled
            ? 'Klaim Dibatalkan'
            : 'Klaim Belum Disetujui',
        body:
            myClaim.notes ??
            'Anda dapat mengajukan klaim ulang dengan bukti yang lebih jelas.',
        proofImageUrl: myClaim.proofImageUrl,
      );
    }

    return _buildStatusNoticeCard(
      isError: false,
      title: 'Menunggu Verifikasi Pelapor',
      body:
          'Bukti Anda: "${myClaim.proofDescription}". Kontak WhatsApp terbuka setelah klaim disetujui.',
      proofImageUrl: myClaim.proofImageUrl,
      actionLabel: 'Batalkan Klaim',
      onAction: _isBusy ? null : () => _cancelMyClaim(myClaim.id),
    );
  }

  Widget _buildMyFoundStatusCard(FoundReportModel myFound, ItemModel item) {
    final proofPreview = _buildMyProofPreview(myFound.proofImageUrl);
    if (myFound.isApproved) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildApprovedHandoffCard(
            title: 'Temuan Dikonfirmasi Pembuat Laporan!',
            subtitle: myFound.notes != null && myFound.notes!.isNotEmpty
                ? 'Catatan pemilik: "${myFound.notes}"'
                : 'Pemilik mengonfirmasi barang tersebut cocok. Hubungi via WhatsApp untuk serah terima.',
            buttonLabel: 'Hubungi Pemilik via WhatsApp',
            onWhatsApp: () => launchWhatsAppHandoff(
              context: context,
              phoneNumber: myFound.reporterPhone ?? item.reporterPhone,
              recipientName:
                  myFound.reporterName ?? item.reporterName ?? 'Pemilik Barang',
              itemTitle: item.title,
              isFoundReport: true,
            ),
          ),
          if (proofPreview != null) ...[
            const SizedBox(height: 10),
            proofPreview,
          ],
        ],
      );
    }

    if (myFound.isRejected || myFound.isCancelled) {
      return _buildStatusNoticeCard(
        isError: true,
        title: myFound.isCancelled
            ? 'Laporan Temuan Dibatalkan'
            : 'Temuan Belum Cocok',
        body:
            myFound.notes ??
            'Pembuat laporan menyatakan informasi belum sesuai.',
        proofImageUrl: myFound.proofImageUrl,
      );
    }

    return _buildStatusNoticeCard(
      isError: false,
      title: 'Menunggu Konfirmasi Pembuat Laporan',
      body:
          'Lokasi temuan: ${myFound.foundLocation}. Kontak WhatsApp terbuka setelah pemilik mengonfirmasi kecocokan.',
      proofImageUrl: myFound.proofImageUrl,
      actionLabel: 'Batalkan Laporan Temuan',
      onAction: _isBusy ? null : () => _cancelMyFoundReport(myFound.id),
    );
  }

  Widget? _buildMyProofPreview(String? proofImageUrl) {
    if (proofImageUrl == null || proofImageUrl.isEmpty) return null;
    return GestureDetector(
      onTap: () => _showProtectedImagePreview(proofImageUrl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Foto Bukti Anda (ketuk untuk memperbesar):',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              proofImageUrl,
              headers: ApiService().authHeaders(),
              height: 110,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIncomingClaimCard(ItemModel item, ClaimModel claim) {
    final badge = _resolveSubmissionBadge(claim.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: claim.isApproved ? AppColors.whatsappBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primaryLight,
                backgroundImage: NetworkImage(
                  claim.claimantAvatar ?? 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200',
                ),
                onBackgroundImageError: (e, s) {},
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      claim.claimantName ?? 'Pengklaim',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (claim.dateFormatted != null)
                      Text(
                        claim.dateFormatted!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textLight,
                        ),
                      ),
                  ],
                ),
              ),
              _buildBadgePill(badge),
            ],
          ),
          const SizedBox(height: 10),
          _buildProofBox('Bukti Kepemilikan:', claim.proofDescription),
          if (claim.proofImageUrl != null &&
              claim.proofImageUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _showProtectedImagePreview(claim.proofImageUrl!),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  claim.proofImageUrl!,
                  headers: ApiService().authHeaders(),
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (claim.canDecide && claim.isPending && item.status == 'aktif')
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: (_isBusy || item.isFlagged)
                        ? null
                        : () => _decideSubmission(
                            isClaim: true,
                            submissionId: claim.id,
                            counterpartyName: claim.claimantName ?? 'Pengklaim',
                            targetStatus: 'ditolak',
                          ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Tolak',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: (_isBusy || item.isFlagged)
                        ? null
                        : () => _decideSubmission(
                            isClaim: true,
                            submissionId: claim.id,
                            counterpartyName: claim.claimantName ?? 'Pengklaim',
                            targetStatus: 'disetujui',
                          ),
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 17,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Setujui Klaim',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.whatsapp,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else if (claim.isPending && claim.canCancel)
            OutlinedButton(
              onPressed: _isBusy ? null : () => _cancelMyClaim(claim.id),
              child: const Text('Batalkan Klaim Saya'),
            )
          else if (claim.isApproved)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => launchWhatsAppHandoff(
                  context: context,
                  phoneNumber: claim.claimantPhone,
                  recipientName: claim.claimantName ?? 'Pengklaim',
                  itemTitle: item.title,
                  isReporterContactingClaimant: true,
                ),
                icon: const Icon(
                  Icons.chat_rounded,
                  size: 17,
                  color: Colors.white,
                ),
                label: const Text(
                  'WhatsApp Serah Terima',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.whatsapp,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildIncomingFoundCard(ItemModel item, FoundReportModel fr) {
    final badge = _resolveSubmissionBadge(fr.status);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: fr.isApproved ? AppColors.whatsappBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.primaryLight,
                backgroundImage: NetworkImage(
                  fr.finderAvatar ?? 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200',
                ),
                onBackgroundImageError: (e, s) {},
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fr.finderName ?? 'Penemu Barang',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Ditemukan di ${fr.foundLocation}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _buildBadgePill(badge),
            ],
          ),
          const SizedBox(height: 10),
          _buildProofBox('Keterangan Temuan:', fr.description),
          if (fr.proofImageUrl != null && fr.proofImageUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _showProtectedImagePreview(fr.proofImageUrl!),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  fr.proofImageUrl!,
                  headers: ApiService().authHeaders(),
                  height: 130,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (fr.canDecide && fr.isPending && item.status == 'aktif')
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: (_isBusy || item.isFlagged)
                        ? null
                        : () => _decideSubmission(
                            isClaim: false,
                            submissionId: fr.id,
                            counterpartyName: fr.finderName ?? 'Penemu',
                            targetStatus: 'ditolak',
                          ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Tolak',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: (_isBusy || item.isFlagged)
                        ? null
                        : () => _decideSubmission(
                            isClaim: false,
                            submissionId: fr.id,
                            counterpartyName: fr.finderName ?? 'Penemu',
                            targetStatus: 'disetujui',
                          ),
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 17,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'Konfirmasi Cocok',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.whatsapp,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            )
          else if (fr.isPending && fr.canCancel)
            OutlinedButton(
              onPressed: _isBusy ? null : () => _cancelMyFoundReport(fr.id),
              child: const Text('Batalkan Temuan Saya'),
            )
          else if (fr.isApproved)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => launchWhatsAppHandoff(
                  context: context,
                  phoneNumber: fr.finderPhone,
                  recipientName: fr.finderName ?? 'Penemu',
                  itemTitle: item.title,
                  isReporterContactingClaimant: true,
                  isFoundReport: true,
                ),
                icon: const Icon(
                  Icons.chat_rounded,
                  size: 17,
                  color: Colors.white,
                ),
                label: const Text(
                  'WhatsApp Serah Terima',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.whatsapp,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildParticipantBottomBar(ItemModel item) {
    final isHilang = item.type == 'hilang';
    final isClosed = item.status == 'ditutup';
    final isVerified = item.status == 'terverifikasi';

    final myClaim = item.myClaim;
    final myFound = item.myFoundReport;

    final isApproved =
        (!isHilang && (myClaim?.isApproved ?? false)) ||
        (isHilang && (myFound?.isApproved ?? false));
    final isPending =
        (!isHilang && (myClaim?.isPending ?? false)) ||
        (isHilang && (myFound?.isPending ?? false));

    final phone = !isHilang
        ? (myClaim?.reporterPhone ?? item.reporterPhone)
        : (myFound?.reporterPhone ?? item.reporterPhone);
    final recipientName = !isHilang
        ? (myClaim?.reporterName ?? item.reporterName ?? 'Pelapor')
        : (myFound?.reporterName ?? item.reporterName ?? 'Pemilik Barang');

    String disabledLabel = 'Laporan Ditutup';
    if (item.isFlagged) {
      disabledLabel = 'Ditahan Admin';
    } else if (isPending) {
      disabledLabel = 'Menunggu Verifikasi';
    } else if (isVerified && !isApproved) {
      disabledLabel = 'Sudah Terverifikasi Pihak Lain';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: isApproved
            ? ElevatedButton.icon(
                onPressed: () => launchWhatsAppHandoff(
                  context: context,
                  phoneNumber: phone,
                  recipientName: recipientName,
                  itemTitle: item.title,
                  isFoundReport: isHilang,
                ),
                icon: const Icon(
                  Icons.chat_rounded,
                  size: 18,
                  color: Colors.white,
                ),
                label: const Text(
                  'Hubungi via WhatsApp (Serah Terima)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.whatsapp,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                  elevation: 0,
                ),
              )
            : ElevatedButton.icon(
                onPressed:
                    (isPending || isClosed || isVerified || item.isFlagged)
                    ? null
                    : (isHilang ? _showFoundReportDialog : _showClaimDialog),
                icon: Icon(
                  isPending
                      ? Icons.hourglass_top_rounded
                      : (isHilang
                            ? Icons.volunteer_activism_outlined
                            : Icons.verified_user_outlined),
                  size: 18,
                  color: Colors.white,
                ),
                label: Text(
                  (isPending || isClosed || isVerified || item.isFlagged)
                      ? disabledLabel
                      : (isHilang
                            ? ((myFound?.isRejected ?? false)
                                  ? 'Kirim Ulang Info Temuan'
                                  : 'Saya Menemukan Barang Ini')
                            : ((myClaim?.isRejected ?? false)
                                  ? 'Ajukan Klaim Ulang'
                                  : 'Ajukan Klaim')),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: AppColors.textLight,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                  elevation: 0,
                ),
              ),
      ),
    );
  }

  Widget _buildReporterSummaryCard(ItemModel item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFBFE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primaryLight,
            backgroundImage: NetworkImage(
              item.reporterAvatar ?? 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=200',
            ),
            onBackgroundImageError: (e, s) {},
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.assignedOfficerName != null
                      ? 'Petugas Penanggung Jawab'
                      : 'Pelapor',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  item.assignedOfficerName ??
                      item.reporterName ??
                      'Pengguna FindIt',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (item.assignedOfficerName != null &&
                    item.reporterName != null &&
                    item.reporterName!.isNotEmpty)
                  Text(
                    'Pelapor awal: ${item.reporterName}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(
            Icons.verified_user_outlined,
            color: AppColors.textLight,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildApprovedHandoffCard({
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback onWhatsApp,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.whatsappBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.whatsappBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: AppColors.whatsapp,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.whatsapp,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: onWhatsApp,
              icon: const Icon(
                Icons.chat_rounded,
                size: 18,
                color: Colors.white,
              ),
              label: Text(
                buttonLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.whatsapp,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusNoticeCard({
    required bool isError,
    required String title,
    required String body,
    String? proofImageUrl,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final proofPreview = _buildMyProofPreview(proofImageUrl);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? AppColors.tagHilangBg : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isError ? const Color(0xFFFDA4AF) : const Color(0xFFFDE68A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isError ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
                color: isError ? AppColors.tagHilang : AppColors.tagMenunggu,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isError
                        ? AppColors.tagHilang
                        : const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              fontSize: 12.5,
              color: isError
                  ? const Color(0xFF9F1239)
                  : const Color(0xFF78350F),
              height: 1.4,
            ),
          ),
          if (proofPreview != null) ...[
            const SizedBox(height: 10),
            proofPreview,
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.error,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 32),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptySubmissionBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildProofBox(String label, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemStatusBadge(String status) {
    final s = status.toLowerCase();
    Color bg;
    Color fg;
    String label;

    switch (s) {
      case 'terverifikasi':
        bg = AppColors.tagDitemukanBg;
        fg = AppColors.tagDitemukan;
        label = 'Terverifikasi';
        break;
      case 'ditutup':
        bg = AppColors.tagDitutupBg;
        fg = AppColors.tagDitutup;
        label = 'Ditutup';
        break;
      case 'aktif':
      default:
        bg = AppColors.primaryLight;
        fg = AppColors.primaryDark;
        label = 'Aktif';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _buildBadgePill(Map<String, dynamic> badge) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: badge['bg'] as Color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        badge['text'] as String,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: badge['color'] as Color,
        ),
      ),
    );
  }

  Map<String, dynamic> _resolveSubmissionBadge(String status) {
    switch (status.toLowerCase()) {
      case 'disetujui':
        return {
          'text': 'Disetujui',
          'color': AppColors.tagDitemukan,
          'bg': AppColors.tagDitemukanBg,
        };
      case 'ditolak':
        return {
          'text': 'Ditolak',
          'color': AppColors.tagHilang,
          'bg': AppColors.tagHilangBg,
        };
      case 'dibatalkan':
        return {
          'text': 'Dibatalkan',
          'color': AppColors.tagDitutup,
          'bg': AppColors.tagDitutupBg,
        };
      case 'menunggu':
      default:
        return {
          'text': 'Menunggu',
          'color': AppColors.tagMenunggu,
          'bg': AppColors.tagMenungguBg,
        };
    }
  }

  Widget _buildMetaRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Text(
          '$label : ',
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _ModalTextField extends StatelessWidget {
  final TextEditingController controller;
  final int maxLines;
  final String hintText;

  const _ModalTextField({
    required this.controller,
    required this.maxLines,
    required this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.inputBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(color: AppColors.textLight, fontSize: 13),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(12),
        ),
      ),
    );
  }
}

class _ModalImagePicker extends StatelessWidget {
  final Uint8List? bytes;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onRemove;

  const _ModalImagePicker({
    required this.bytes,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    if (bytes != null) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes!,
              height: 120,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPickCamera,
            icon: const Icon(Icons.camera_alt_outlined, size: 17),
            label: const Text('Foto Bukti', style: TextStyle(fontSize: 12.5)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onPickGallery,
            icon: const Icon(Icons.photo_library_outlined, size: 17),
            label: const Text('Dari Galeri', style: TextStyle(fontSize: 12.5)),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
        ),
      ],
    );
  }
}

class _EditItemDialog extends StatefulWidget {
  final String initialTitle;
  final String initialSpecificLocation;
  final String initialDescription;

  const _EditItemDialog({
    required this.initialTitle,
    required this.initialSpecificLocation,
    required this.initialDescription,
  });

  @override
  State<_EditItemDialog> createState() => _EditItemDialogState();
}

class _EditItemDialogState extends State<_EditItemDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _locCtrl;
  late final TextEditingController _descCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.initialTitle);
    _locCtrl = TextEditingController(text: widget.initialSpecificLocation);
    _descCtrl = TextEditingController(text: widget.initialDescription);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _locCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Edit Laporan',
        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Nama Barang'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _locCtrl,
              decoration: const InputDecoration(labelText: 'Lokasi Spesifik'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Deskripsi'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, {
            'title': _titleCtrl.text.trim(),
            'specificLocation': _locCtrl.text.trim(),
            'description': _descCtrl.text.trim(),
          }),
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          child: const Text('Simpan', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

class _DecideSubmissionDialog extends StatefulWidget {
  final bool isApprove;
  final bool isClaim;
  final String counterpartyName;

  const _DecideSubmissionDialog({
    required this.isApprove,
    required this.isClaim,
    required this.counterpartyName,
  });

  @override
  State<_DecideSubmissionDialog> createState() =>
      _DecideSubmissionDialogState();
}

class _DecideSubmissionDialogState extends State<_DecideSubmissionDialog> {
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.isApprove
            ? (widget.isClaim
                  ? 'Setujui Pengajuan Klaim?'
                  : 'Konfirmasi Temuan Cocok?')
            : 'Tolak Pengajuan?',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.isApprove
                ? 'Setelah disetujui, status laporan menjadi terverifikasi dan tombol WhatsApp aktif bagi Anda dan ${widget.counterpartyName} untuk mengatur serah terima. Laporan tetap terbuka hingga barang benar-benar diserahkan.'
                : 'Pengirim akan diberi tahu bahwa informasi/bukti belum sesuai.',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _noteController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: widget.isApprove
                  ? 'Catatan Serah Terima'
                  : 'Alasan Penolakan',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              isDense: true,
            ),
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, _noteController.text.trim()),
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.isApprove
                ? AppColors.whatsapp
                : AppColors.error,
          ),
          child: Text(
            widget.isApprove ? 'Ya, Setujui' : 'Tolak',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _ClaimSheet extends StatefulWidget {
  final int itemId;
  final ImagePicker picker;

  const _ClaimSheet({required this.itemId, required this.picker});

  @override
  State<_ClaimSheet> createState() => _ClaimSheetState();
}

class _ClaimSheetState extends State<_ClaimSheet> {
  final TextEditingController _proofController = TextEditingController();
  Uint8List? _proofImageBytes;
  String? _proofImageName;
  String? _errorMessage;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _proofController.dispose();
    super.dispose();
  }

  Future<void> _pickProof(ImageSource source) async {
    final picked = source == ImageSource.camera
        ? await PhotoPickerHelper.pickFromCamera(
            context,
            picker: widget.picker,
            onError: (msg) {
              if (mounted) setState(() => _errorMessage = msg);
            },
          )
        : await PhotoPickerHelper.pickFromGallery(
            picker: widget.picker,
            onError: (msg) {
              if (mounted) setState(() => _errorMessage = msg);
            },
          );
    if (picked != null && mounted) {
      setState(() {
        _proofImageBytes = picked.bytes;
        _proofImageName = picked.name;
        _errorMessage = null;
      });
    }
  }

  Future<void> _submit() async {
    final desc = _proofController.text.trim();
    if (desc.length < 5) {
      setState(
        () => _errorMessage = 'Tuliskan bukti kepemilikan minimal 5 karakter.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final res = await ApiService().submitClaim(
      itemId: widget.itemId,
      proofDescription: desc,
      proofImageBytes: _proofImageBytes,
      proofImageName: _proofImageName,
    );
    if (!mounted) return;
    Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Ajukan Klaim Kepemilikan',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Sebutkan ciri khusus atau bukti kepemilikan barang ini untuk diperiksa oleh penanggung jawab laporan:',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: const TextStyle(color: AppColors.error, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            _ModalTextField(
              controller: _proofController,
              maxLines: 3,
              hintText: 'Contoh: Di dalamnya ada KTM atas nama saya & stiker kuning...',
            ),
            const SizedBox(height: 12),
            _ModalImagePicker(
              bytes: _proofImageBytes,
              onPickCamera: () => _pickProof(ImageSource.camera),
              onPickGallery: () => _pickProof(ImageSource.gallery),
              onRemove: () => setState(() {
                _proofImageBytes = null;
                _proofImageName = null;
              }),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Kirim Pengajuan Klaim',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoundReportSheet extends StatefulWidget {
  final int itemId;
  final ImagePicker picker;

  const _FoundReportSheet({required this.itemId, required this.picker});

  @override
  State<_FoundReportSheet> createState() => _FoundReportSheetState();
}

class _FoundReportSheetState extends State<_FoundReportSheet> {
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final DateTime _foundDate = DateTime.now();
  Uint8List? _proofImageBytes;
  String? _proofImageName;
  String? _errorMessage;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _locationController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickProof(ImageSource source) async {
    final picked = source == ImageSource.camera
        ? await PhotoPickerHelper.pickFromCamera(
            context,
            picker: widget.picker,
            onError: (msg) {
              if (mounted) setState(() => _errorMessage = msg);
            },
          )
        : await PhotoPickerHelper.pickFromGallery(
            picker: widget.picker,
            onError: (msg) {
              if (mounted) setState(() => _errorMessage = msg);
            },
          );
    if (picked != null && mounted) {
      setState(() {
        _proofImageBytes = picked.bytes;
        _proofImageName = picked.name;
        _errorMessage = null;
      });
    }
  }

  Future<void> _submit() async {
    final loc = _locationController.text.trim();
    final desc = _descController.text.trim();
    if (loc.isEmpty || desc.length < 5) {
      setState(() {
        _errorMessage =
            'Lengkapi lokasi dan deskripsi temuan (min 5 karakter).';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final res = await ApiService().submitFoundReport(
      itemId: widget.itemId,
      foundLocation: loc,
      foundDate: DateFormat('yyyy-MM-dd').format(_foundDate),
      description: desc,
      proofImageBytes: _proofImageBytes,
      proofImageName: _proofImageName,
    );
    if (!mounted) return;
    Navigator.pop(context, res);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Saya Menemukan Barang Ini',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Kirim informasi lokasi penemuan dan ciri barang yang Anda temukan untuk diverifikasi pemiliknya. Kontak WhatsApp terbuka setelah pemilik mengonfirmasi kecocokan.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                style: const TextStyle(color: AppColors.error, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            _ModalTextField(
              controller: _locationController,
              maxLines: 1,
              hintText:
                  'Lokasi barang ditemukan (misal: Pos Satpam / Gedung A)',
            ),
            const SizedBox(height: 10),
            _ModalTextField(
              controller: _descController,
              maxLines: 3,
              hintText: 'Sebutkan kondisi atau ciri khusus barang yang Anda temukan...',
            ),
            const SizedBox(height: 12),
            _ModalImagePicker(
              bytes: _proofImageBytes,
              onPickCamera: () => _pickProof(ImageSource.camera),
              onPickGallery: () => _pickProof(ImageSource.gallery),
              onRemove: () => setState(() {
                _proofImageBytes = null;
                _proofImageName = null;
              }),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Kirim Informasi Temuan',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

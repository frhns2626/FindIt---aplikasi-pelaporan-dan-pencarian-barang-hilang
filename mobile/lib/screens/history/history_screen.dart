import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_service.dart';
import '../../core/utils/whatsapp_launcher.dart';
import '../../models/claim_model.dart';
import '../../models/found_report_model.dart';
import '../../models/item_model.dart';
import '../detail/detail_screen.dart';

class HistoryScreen extends StatefulWidget {
  final int initialTab;
  final int refreshSignal;
  const HistoryScreen({super.key, this.initialTab = 0, this.refreshSignal = 0});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late int _selectedTab; // 0: Laporan Saya, 1: Klaim Saya, 2: Temuan Saya
  bool isLoading = true;
  bool _loadingMore = false;
  int _generation = 0;
  final _pages = [0, 0, 0];
  final _hasMore = [false, false, false];
  final List<String?> _errors = [null, null, null];
  List<ItemModel> myReports = [];
  List<ClaimModel> myClaims = [];
  List<FoundReportModel> myFoundReports = [];

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshSignal != widget.refreshSignal) _loadHistory();
  }

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final generation = ++_generation;
    setState(() {
      isLoading = true;
      _loadingMore = false;
    });
    final api = ApiService();
    final results = await Future.wait<dynamic>([
      api.getMyReportsPage(),
      api.getMyClaimsPage(),
      api.getMyFoundReportsPage(),
    ]);
    if (!mounted || generation != _generation) return;
    setState(() {
      for (var i = 0; i < 3; i++) {
        final result = results[i] as PagedResult;
        _errors[i] = result.error;
        if (result.success) {
          _pages[i] = result.currentPage;
          _hasMore[i] = result.hasMore;
          switch (i) {
            case 0:
              myReports = result.items.cast<ItemModel>();
            case 1:
              myClaims = result.items.cast<ClaimModel>();
            case 2:
              myFoundReports = result.items.cast<FoundReportModel>();
          }
        }
      }
      isLoading = false;
    });
  }

  Future<void> _loadMore() async {
    if (_loadingMore || isLoading) return;
    final tab = _selectedTab;
    if (_pages[tab] == 0) {
      await _loadHistory();
      return;
    }
    final generation = _generation;
    setState(() => _loadingMore = true);
    final api = ApiService();
    final page = _pages[tab] + 1;
    final PagedResult result = switch (tab) {
      0 => await api.getMyReportsPage(page: page),
      1 => await api.getMyClaimsPage(page: page),
      _ => await api.getMyFoundReportsPage(page: page),
    };
    if (!mounted || generation != _generation) return;
    setState(() {
      _loadingMore = false;
      _errors[tab] = result.error;
      if (result.success) {
        _pages[tab] = result.currentPage;
        _hasMore[tab] = result.hasMore;
        switch (tab) {
          case 0:
            final ids = myReports.map((e) => e.id).toSet();
            myReports.addAll(
              result.items.cast<ItemModel>().where((e) => ids.add(e.id)),
            );
          case 1:
            final ids = myClaims.map((e) => e.id).toSet();
            myClaims.addAll(
              result.items.cast<ClaimModel>().where((e) => ids.add(e.id)),
            );
          case 2:
            final ids = myFoundReports.map((e) => e.id).toSet();
            myFoundReports.addAll(
              result.items.cast<FoundReportModel>().where((e) => ids.add(e.id)),
            );
        }
      }
    });
  }

  Future<void> _openItemDetail(ItemModel item) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailScreen(item: item)),
    );
    if (mounted) {
      _loadHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = ['Laporan Saya', 'Klaim Saya', 'Temuan Saya'];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_rounded,
                  color: AppColors.textPrimary,
                  size: 20,
                ),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: const Text(
          'Riwayat',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F2F6),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: List.generate(tabs.length, (i) {
                    final active = _selectedTab == i;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedTab = i),
                        child: Container(
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            tabs[i],
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: active
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),

            const SizedBox(height: 10),
            if (_errors[_selectedTab] != null)
              TextButton.icon(
                onPressed: _pages[_selectedTab] == 0 ? _loadHistory : _loadMore,
                icon: const Icon(Icons.refresh),
                label: Text(_errors[_selectedTab]!),
              ),
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadHistory,
                      child: _selectedTab == 0
                          ? _buildReportsList()
                          : (_selectedTab == 1
                                ? _buildClaimsList()
                                : _buildFoundReportsList()),
                    ),
            ),
            if (_hasMore[_selectedTab] && !isLoading)
              TextButton(
                onPressed: _loadingMore ? null : _loadMore,
                child: Text(_loadingMore ? 'Memuat...' : 'Muat Lebih Banyak'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportsList() {
    if (myReports.isEmpty) {
      return _buildEmptyList(
        'Belum ada laporan yang Anda buat atau ditugaskan.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 36),
      itemCount: myReports.length,
      itemBuilder: (context, index) {
        final item = myReports[index];
        final badgeData = _resolveBadge(item.status);
        final pendingCount = item.totalPendingReviews;

        return GestureDetector(
          onTap: () => _openItemDetail(item),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: pendingCount > 0 ? AppColors.primary : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildThumb(item.imageUrl),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${item.type == 'hilang' ? 'Hilang' : 'Ditemukan'}${item.isEntrusted ? ' • Titipan' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.dateFormatted ?? '-',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStatusPill(badgeData),
                  ],
                ),
                if (pendingCount > 0) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fact_check_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$pendingCount pengajuan menunggu pemeriksaan Anda',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildClaimsList() {
    if (myClaims.isEmpty) {
      return _buildEmptyList('Belum ada pengajuan klaim yang Anda kirim.');
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 36),
      itemCount: myClaims.length,
      itemBuilder: (context, index) {
        final claim = myClaims[index];
        final badgeData = _resolveBadge(claim.status);

        final linkedItem = ItemModel(
          id: claim.itemId ?? 0,
          title: claim.itemTitle ?? 'Barang Kampus',
          type: claim.itemType ?? 'ditemukan',
          status: claim.itemStatus ?? 'aktif',
          locationName: claim.locationName,
          categoryName: claim.categoryName,
          dateFormatted: claim.dateFormatted,
          imageUrl: claim.itemImageUrl ?? '',
          reporterId: claim.reporterId,
          reporterName: claim.reporterName,
          reporterAvatar: claim.reporterAvatar,
          reporterPhone: claim.reporterPhone,
          myClaim: claim,
        );

        return GestureDetector(
          onTap: claim.itemId != null
              ? () => _openItemDetail(linkedItem)
              : null,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: claim.isApproved
                    ? AppColors.whatsappBorder
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildThumb(claim.itemImageUrl ?? ''),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            claim.itemTitle ?? 'Barang Kampus',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            claim.proofDescription,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            claim.dateFormatted ?? '-',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStatusPill(badgeData),
                  ],
                ),
                if (claim.isApproved) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => launchWhatsAppHandoff(
                        context: context,
                        phoneNumber: claim.reporterPhone,
                        recipientName: claim.reporterName ?? 'Pelapor',
                        itemTitle: claim.itemTitle ?? 'Barang',
                      ),
                      icon: const Icon(
                        Icons.chat_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'WhatsApp Serah Terima Barang',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.whatsapp,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFoundReportsList() {
    if (myFoundReports.isEmpty) {
      return _buildEmptyList(
        'Belum ada laporan temuan ("Saya Menemukan Barang Ini") yang Anda kirim.',
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 36),
      itemCount: myFoundReports.length,
      itemBuilder: (context, index) {
        final fr = myFoundReports[index];
        final badgeData = _resolveBadge(fr.status);

        final linkedItem = ItemModel(
          id: fr.itemId ?? 0,
          title: fr.itemTitle ?? 'Barang Hilang',
          type: fr.itemType ?? 'hilang',
          status: fr.itemStatus ?? 'aktif',
          dateFormatted: fr.dateFormatted,
          imageUrl: fr.itemImageUrl ?? '',
          reporterId: fr.reporterId,
          reporterName: fr.reporterName,
          reporterAvatar: fr.reporterAvatar,
          reporterPhone: fr.reporterPhone,
          myFoundReport: fr,
        );

        return GestureDetector(
          onTap: fr.itemId != null ? () => _openItemDetail(linkedItem) : null,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: fr.isApproved
                    ? AppColors.whatsappBorder
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildThumb(fr.itemImageUrl ?? ''),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            fr.itemTitle ?? 'Barang Hilang',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Ditemukan di ${fr.foundLocation}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            fr.dateFormatted ?? '-',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textLight,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStatusPill(badgeData),
                  ],
                ),
                if (fr.isApproved) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => launchWhatsAppHandoff(
                        context: context,
                        phoneNumber: fr.reporterPhone,
                        recipientName: fr.reporterName ?? 'Pemilik Barang',
                        itemTitle: fr.itemTitle ?? 'Barang',
                        isFoundReport: true,
                      ),
                      icon: const Icon(
                        Icons.chat_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'WhatsApp Pemilik untuk Serah Terima',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.whatsapp,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyList(String msg) {
    return ListView(
      children: [
        const SizedBox(height: 80),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Center(
            child: Text(
              msg,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildThumb(String url) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url,
        width: 62,
        height: 62,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: 62,
          height: 62,
          color: AppColors.accent,
          child: const Icon(
            Icons.inventory_2_outlined,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(Map<String, dynamic> badgeData) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: badgeData['bg'] as Color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        badgeData['text'] as String,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: badgeData['color'] as Color,
        ),
      ),
    );
  }

  Map<String, dynamic> _resolveBadge(String status) {
    switch (status.toLowerCase()) {
      case 'terverifikasi':
        return {
          'text': 'Terverifikasi',
          'color': AppColors.tagDitemukan,
          'bg': AppColors.tagDitemukanBg,
        };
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
        return {
          'text': 'Menunggu',
          'color': AppColors.tagMenunggu,
          'bg': AppColors.tagMenungguBg,
        };
      case 'aktif':
        return {
          'text': 'Aktif',
          'color': AppColors.primaryDark,
          'bg': AppColors.primaryLight,
        };
      case 'ditutup':
      default:
        return {
          'text': 'Ditutup',
          'color': AppColors.tagDitutup,
          'bg': AppColors.tagDitutupBg,
        };
    }
  }
}

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_service.dart';
import '../../models/notification_model.dart';
import '../detail/detail_screen.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool isLoading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 0;
  int _generation = 0;
  String? _error;
  List<NotificationModel> notifications = [];

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications({bool loadMore = false}) async {
    if (loadMore && (_loadingMore || isLoading)) return;
    final generation = loadMore ? _generation : ++_generation;
    setState(() {
      if (loadMore) {
        _loadingMore = true;
      } else {
        isLoading = true;
        _loadingMore = false;
      }
    });
    final result = await ApiService().getNotificationsPage(
      page: loadMore ? _page + 1 : 1,
    );
    await ApiService().fetchUnreadNotificationCount();
    if (!mounted || generation != _generation) return;
    setState(() {
      _error = result.error;
      if (result.success) {
        if (loadMore) {
          final ids = notifications.map((e) => e.id).toSet();
          notifications.addAll(result.items.where((e) => ids.add(e.id)));
        } else {
          notifications = result.items;
        }
        _page = result.currentPage;
        _hasMore = result.hasMore;
      }
      isLoading = false;
      _loadingMore = false;
    });
  }

  Future<void> _markAllAsRead() async {
    final ok = await ApiService().markAllNotificationsRead();
    if (!mounted || !ok) return;
    setState(() {
      notifications = notifications
          .map((n) => n.copyWith(isRead: true))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = notifications.any((n) => !n.isRead);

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
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Notifikasi',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          if (hasUnread)
            IconButton(
              icon: const Icon(
                Icons.done_all_rounded,
                color: AppColors.primary,
              ),
              tooltip: 'Tandai semua dibaca',
              onPressed: _markAllAsRead,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_error != null)
              TextButton.icon(
                onPressed: () => _fetchNotifications(loadMore: _page > 0),
                icon: const Icon(Icons.refresh),
                label: Text(_error!),
              ),
            Expanded(
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : notifications.isEmpty
                  ? RefreshIndicator(
                      onRefresh: _fetchNotifications,
                      child: ListView(
                        children: const [
                          SizedBox(height: 180),
                          Center(
                            child: Text(
                              'Tidak ada notifikasi baru.',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _fetchNotifications,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        itemCount: notifications.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 20, color: AppColors.border),
                        itemBuilder: (context, index) {
                          final notif = notifications[index];
                          final iconData = _resolveIcon(notif.type);

                          return InkWell(
                            onTap: () async {
                              if (!notif.isRead) {
                                final ok = await ApiService()
                                    .markNotificationRead(notif.id);
                                if (!context.mounted) return;
                                if (!ok) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Gagal menandai notifikasi. Silakan coba lagi.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                setState(() {
                                  notifications[index] = notif.copyWith(
                                    isRead: true,
                                  );
                                });
                              }
                              if (notif.referenceId == null) return;
                              final item = await ApiService().getItemDetail(
                                notif.referenceId!,
                              );
                              if (!context.mounted) return;
                              if (item != null) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => DetailScreen(item: item),
                                  ),
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: notif.isRead
                                    ? Colors.transparent
                                    : AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: iconData['bg'] as Color,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      iconData['icon'] as IconData,
                                      color: iconData['color'] as Color,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                notif.title,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: notif.isRead
                                                      ? FontWeight.w600
                                                      : FontWeight.w800,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              notif.timeAgo,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textLight,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          notif.message,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textSecondary,
                                            height: 1.35,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
            if (_hasMore && !isLoading)
              TextButton(
                onPressed: _loadingMore
                    ? null
                    : () => _fetchNotifications(loadMore: true),
                child: Text(_loadingMore ? 'Memuat...' : 'Muat Lebih Banyak'),
              ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _resolveIcon(String type) {
    switch (type) {
      case 'reminder':
        return {
          'icon': Icons.notifications_none_rounded,
          'color': const Color(0xFFF39C12),
          'bg': const Color(0xFFFFF6E5),
        };
      case 'claim_status':
        return {
          'icon': Icons.check_circle_outline_rounded,
          'color': const Color(0xFF00B894),
          'bg': const Color(0xFFE8FAF4),
        };
      case 'system_info':
      default:
        return {
          'icon': Icons.info_outline_rounded,
          'color': const Color(0xFF0984E3),
          'bg': const Color(0xFFEAF4FD),
        };
    }
  }
}

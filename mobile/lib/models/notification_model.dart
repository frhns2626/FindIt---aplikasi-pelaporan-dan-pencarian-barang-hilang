class NotificationModel {
  final int id;
  final String title;
  final String message;
  final String type; // 'reminder', 'claim_status', 'system_info'
  final bool isRead;
  final String timeAgo;
  final int? referenceId;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.timeAgo,
    this.referenceId,
  });

  NotificationModel copyWith({bool? isRead}) {
    return NotificationModel(
      id: id,
      title: title,
      message: message,
      type: type,
      isRead: isRead ?? this.isRead,
      timeAgo: timeAgo,
      referenceId: referenceId,
    );
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      type: json['type'] ?? 'reminder',
      isRead: json['is_read'] ?? false,
      timeAgo: json['time_ago'] ?? '',
      referenceId: json['reference_id'],
    );
  }
}

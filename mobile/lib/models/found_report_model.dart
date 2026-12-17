class FoundReportModel {
  final int id;
  final int? itemId;
  final String? itemTitle;
  final String? itemType;
  final String? itemStatus;
  final String? itemImageUrl;
  final String foundLocation;
  final String? foundDate;
  final String description;
  final String? proofImageUrl;
  final String status; // 'menunggu', 'disetujui', 'ditolak', 'dibatalkan'
  final bool canDecide;
  final bool canCancel;
  final String? notes;
  final String? dateFormatted;
  final int? finderId;
  final String? finderName;
  final String? finderAvatar;
  final String? finderPhone;
  final int? reporterId;
  final String? reporterName;
  final String? reporterAvatar;
  final String? reporterPhone;

  const FoundReportModel({
    required this.id,
    this.itemId,
    this.itemTitle,
    this.itemType,
    this.itemStatus,
    this.itemImageUrl,
    required this.foundLocation,
    this.foundDate,
    required this.description,
    this.proofImageUrl,
    required this.status,
    this.canDecide = false,
    this.canCancel = false,
    this.notes,
    this.dateFormatted,
    this.finderId,
    this.finderName,
    this.finderAvatar,
    this.finderPhone,
    this.reporterId,
    this.reporterName,
    this.reporterAvatar,
    this.reporterPhone,
  });

  bool get isPending => status.toLowerCase() == 'menunggu';
  bool get isApproved => status.toLowerCase() == 'disetujui';
  bool get isRejected => status.toLowerCase() == 'ditolak';
  bool get isCancelled => status.toLowerCase() == 'dibatalkan';

  factory FoundReportModel.fromJson(Map<String, dynamic> json) {
    final finder = json['finder'] is Map<String, dynamic>
        ? json['finder'] as Map<String, dynamic>
        : null;
    final reporter = json['reporter'] is Map<String, dynamic>
        ? json['reporter'] as Map<String, dynamic>
        : null;

    return FoundReportModel(
      id: json['id'] ?? 0,
      itemId: json['item_id'],
      itemTitle: json['title'],
      itemType: json['type'],
      itemStatus: json['item_status'],
      itemImageUrl: json['image_url'],
      foundLocation: json['found_location'] ?? '',
      foundDate: json['found_date'],
      description: json['description'] ?? '',
      proofImageUrl: json['proof_image_url'],
      status: (json['status'] ?? 'menunggu').toString(),
      canDecide: json['can_decide'] ?? false,
      canCancel: json['can_cancel'] ?? false,
      notes: json['notes'],
      dateFormatted: json['date'],
      finderId: finder?['id'],
      finderName: finder?['name'],
      finderAvatar: finder?['avatar'],
      finderPhone: finder?['phone_number'],
      reporterId: reporter?['id'],
      reporterName: reporter?['name'],
      reporterAvatar: reporter?['avatar'],
      reporterPhone: reporter?['phone_number'],
    );
  }
}

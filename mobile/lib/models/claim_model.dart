class ClaimModel {
  final int id;
  final int? itemId;
  final String? itemTitle;
  final String? itemType;
  final String? itemStatus;
  final String? itemImageUrl;
  final String? locationName;
  final String? categoryName;
  final String status; // 'menunggu', 'disetujui', 'ditolak'
  final bool canDecide;
  final bool canCancel;
  final String proofDescription;
  final String? proofImageUrl;
  final String? notes;
  final String? dateFormatted;
  final int? claimantId;
  final String? claimantName;
  final String? claimantAvatar;
  final String? claimantPhone;
  final int? reporterId;
  final String? reporterName;
  final String? reporterAvatar;
  final String? reporterPhone;

  const ClaimModel({
    required this.id,
    this.itemId,
    this.itemTitle,
    this.itemType,
    this.itemStatus,
    this.itemImageUrl,
    this.locationName,
    this.categoryName,
    required this.status,
    this.canDecide = false,
    this.canCancel = false,
    required this.proofDescription,
    this.proofImageUrl,
    this.notes,
    this.dateFormatted,
    this.claimantId,
    this.claimantName,
    this.claimantAvatar,
    this.claimantPhone,
    this.reporterId,
    this.reporterName,
    this.reporterAvatar,
    this.reporterPhone,
  });

  bool get isPending => status.toLowerCase() == 'menunggu';
  bool get isApproved => status.toLowerCase() == 'disetujui';
  bool get isRejected => status.toLowerCase() == 'ditolak';
  bool get isCancelled => status.toLowerCase() == 'dibatalkan';

  ClaimModel copyWith({
    String? status,
    String? notes,
    String? claimantPhone,
    String? reporterPhone,
    String? itemStatus,
  }) {
    return ClaimModel(
      id: id,
      itemId: itemId,
      itemTitle: itemTitle,
      itemType: itemType,
      itemStatus: itemStatus ?? this.itemStatus,
      itemImageUrl: itemImageUrl,
      locationName: locationName,
      categoryName: categoryName,
      status: status ?? this.status,
      canDecide: canDecide,
      canCancel: canCancel,
      proofDescription: proofDescription,
      proofImageUrl: proofImageUrl,
      notes: notes ?? this.notes,
      dateFormatted: dateFormatted,
      claimantId: claimantId,
      claimantName: claimantName,
      claimantAvatar: claimantAvatar,
      claimantPhone: claimantPhone ?? this.claimantPhone,
      reporterId: reporterId,
      reporterName: reporterName,
      reporterAvatar: reporterAvatar,
      reporterPhone: reporterPhone ?? this.reporterPhone,
    );
  }

  factory ClaimModel.fromJson(Map<String, dynamic> json) {
    final claimant = json['claimant'] is Map<String, dynamic>
        ? json['claimant'] as Map<String, dynamic>
        : null;
    final reporter = json['reporter'] is Map<String, dynamic>
        ? json['reporter'] as Map<String, dynamic>
        : null;

    return ClaimModel(
      id: json['id'] ?? 0,
      itemId: json['item_id'],
      itemTitle: json['title'],
      itemType: json['type'],
      itemStatus: json['item_status'],
      itemImageUrl: json['image_url'],
      locationName: json['location_name'],
      categoryName: json['category_name'],
      status: (json['claim_status'] ?? json['status'] ?? 'menunggu').toString(),
      canDecide: json['can_decide'] ?? false,
      canCancel: json['can_cancel'] ?? false,
      proofDescription: json['proof_description'] ?? '',
      proofImageUrl: json['proof_image_url'] ?? json['proof_image'],
      notes: json['notes'],
      dateFormatted: json['date'],
      claimantId: claimant?['id'],
      claimantName: claimant?['name'],
      claimantAvatar: claimant?['avatar'],
      claimantPhone: claimant?['phone_number'],
      reporterId: reporter?['id'],
      reporterName: reporter?['name'],
      reporterAvatar: reporter?['avatar'],
      reporterPhone: reporter?['phone_number'],
    );
  }
}

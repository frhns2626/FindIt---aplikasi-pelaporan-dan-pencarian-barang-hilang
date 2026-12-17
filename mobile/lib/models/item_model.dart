import 'claim_model.dart';
import 'found_report_model.dart';

class ItemModel {
  final int id;
  final String title;
  final String type; // 'hilang' or 'ditemukan'
  final String status; // 'aktif', 'terverifikasi', 'ditutup'
  final int? categoryId;
  final String? categoryName;
  final int? locationId;
  final String? locationName;
  final String? specificLocation;
  final String? incidentDate;
  final String? dateFormatted;
  final String? description;
  final String imageUrl;
  final List<String> images;
  final int? reporterId;
  final String? reporterName;
  final String? reporterAvatar;
  final String? reporterPhone;
  final bool isMyItem;
  final bool canManage;
  final bool canDelete;
  final bool canClose;
  final bool isEntrusted;
  final bool isFlagged;
  final String? assignedOfficerName;
  final int pendingClaimsCount;
  final int pendingFoundReportsCount;
  final ClaimModel? myClaim;
  final List<ClaimModel> claims;
  final FoundReportModel? myFoundReport;
  final List<FoundReportModel> foundReports;
  final String? closedAt;

  ItemModel({
    required this.id,
    required this.title,
    required this.type,
    required this.status,
    this.categoryId,
    this.categoryName,
    this.locationId,
    this.locationName,
    this.specificLocation,
    this.incidentDate,
    this.dateFormatted,
    this.description,
    required this.imageUrl,
    this.images = const [],
    this.reporterId,
    this.reporterName,
    this.reporterAvatar,
    this.reporterPhone,
    this.isMyItem = false,
    this.canManage = false,
    this.canDelete = false,
    this.canClose = false,
    this.isEntrusted = false,
    this.isFlagged = false,
    this.assignedOfficerName,
    this.pendingClaimsCount = 0,
    this.pendingFoundReportsCount = 0,
    this.myClaim,
    this.claims = const [],
    this.myFoundReport,
    this.foundReports = const [],
    this.closedAt,
  });

  int get totalPendingReviews => pendingClaimsCount + pendingFoundReportsCount;

  ItemModel copyWith({
    String? title,
    String? status,
    String? description,
    String? specificLocation,
    String? reporterPhone,
    bool? isMyItem,
    bool? canManage,
    bool? canDelete,
    bool? canClose,
    int? pendingClaimsCount,
    int? pendingFoundReportsCount,
    ClaimModel? myClaim,
    List<ClaimModel>? claims,
    FoundReportModel? myFoundReport,
    List<FoundReportModel>? foundReports,
  }) {
    return ItemModel(
      id: id,
      title: title ?? this.title,
      type: type,
      status: status ?? this.status,
      categoryId: categoryId,
      categoryName: categoryName,
      locationId: locationId,
      locationName: locationName,
      specificLocation: specificLocation ?? this.specificLocation,
      incidentDate: incidentDate,
      dateFormatted: dateFormatted,
      description: description ?? this.description,
      imageUrl: imageUrl,
      images: images,
      reporterId: reporterId,
      reporterName: reporterName,
      reporterAvatar: reporterAvatar,
      reporterPhone: reporterPhone ?? this.reporterPhone,
      isMyItem: isMyItem ?? this.isMyItem,
      canManage: canManage ?? this.canManage,
      canDelete: canDelete ?? this.canDelete,
      canClose: canClose ?? this.canClose,
      isEntrusted: isEntrusted,
      isFlagged: isFlagged,
      assignedOfficerName: assignedOfficerName,
      pendingClaimsCount: pendingClaimsCount ?? this.pendingClaimsCount,
      pendingFoundReportsCount:
          pendingFoundReportsCount ?? this.pendingFoundReportsCount,
      myClaim: myClaim ?? this.myClaim,
      claims: claims ?? this.claims,
      myFoundReport: myFoundReport ?? this.myFoundReport,
      foundReports: foundReports ?? this.foundReports,
      closedAt: closedAt,
    );
  }

  factory ItemModel.fromJson(Map<String, dynamic> json) {
    final imgList = <String>[];
    if (json['images'] != null && json['images'] is List) {
      for (final img in json['images']) {
        if (img is Map && img['url'] != null) {
          imgList.add(img['url']);
        } else if (img is String) {
          imgList.add(img);
        }
      }
    }

    String mainImg = json['image_url'] ?? json['primary_image'] ?? '';
    if (mainImg.isEmpty && imgList.isNotEmpty) {
      mainImg = imgList.first;
    }

    final reporter = json['reporter'] is Map<String, dynamic>
        ? json['reporter'] as Map<String, dynamic>
        : null;
    final assignedOfficer = json['assigned_officer'] is Map<String, dynamic>
        ? json['assigned_officer'] as Map<String, dynamic>
        : null;
    final catMap = json['category'] is Map<String, dynamic>
        ? json['category'] as Map<String, dynamic>
        : null;
    final locMap = json['location'] is Map<String, dynamic>
        ? json['location'] as Map<String, dynamic>
        : null;

    final myClaimJson = json['my_claim'];
    final claimsJson = json['claims'];
    final myFoundJson = json['my_found_report'];
    final foundJson = json['found_reports'];

    return ItemModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      type: json['type'] ?? 'hilang',
      status: json['status'] ?? 'aktif',
      categoryId: catMap?['id'],
      categoryName: json['category_name'] ?? catMap?['name'],
      locationId: locMap?['id'],
      locationName: json['location_name'] ?? locMap?['name'],
      specificLocation: json['specific_location'],
      incidentDate: json['incident_date'],
      dateFormatted: json['date_formatted'] ?? json['date'],
      description: json['description'],
      imageUrl: mainImg,
      images: imgList.isNotEmpty
          ? imgList
          : (mainImg.isNotEmpty ? [mainImg] : []),
      reporterId: reporter?['id'] ?? json['user_id'],
      reporterName: reporter?['name'],
      reporterAvatar: reporter?['avatar'],
      reporterPhone: reporter?['phone_number'],
      isMyItem: json['is_my_item'] ?? false,
      canManage: json['can_manage'] ?? (json['is_my_item'] ?? false),
      canDelete: json['can_delete'] ?? false,
      canClose: json['can_close'] ?? false,
      isEntrusted: json['is_entrusted'] ?? false,
      isFlagged: json['is_flagged'] ?? false,
      assignedOfficerName: assignedOfficer?['name'],
      pendingClaimsCount: json['pending_claims_count'] ?? 0,
      pendingFoundReportsCount: json['pending_found_reports_count'] ?? 0,
      myClaim: myClaimJson is Map<String, dynamic>
          ? ClaimModel.fromJson(myClaimJson)
          : null,
      claims: claimsJson is List
          ? claimsJson
                .whereType<Map<String, dynamic>>()
                .map(ClaimModel.fromJson)
                .toList()
          : const [],
      myFoundReport: myFoundJson is Map<String, dynamic>
          ? FoundReportModel.fromJson(myFoundJson)
          : null,
      foundReports: foundJson is List
          ? foundJson
                .whereType<Map<String, dynamic>>()
                .map(FoundReportModel.fromJson)
                .toList()
          : const [],
      closedAt: json['closed_at'],
    );
  }
}

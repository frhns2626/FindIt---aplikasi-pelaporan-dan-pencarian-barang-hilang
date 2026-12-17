import 'dart:async';
import 'dart:convert';

import 'session_client.dart';
import 'session_store.dart';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/category_model.dart';
import '../../models/claim_model.dart';
import '../../models/found_report_model.dart';
import '../../models/item_model.dart';
import '../../models/location_model.dart';
import '../../models/notification_model.dart';
import '../../models/user_model.dart';
import '../constants/api_endpoints.dart';
import '../utils/photo_picker.dart';

class ApiActionResult<T> {
  final bool success;
  final String message;
  final T? data;

  const ApiActionResult({
    required this.success,
    required this.message,
    this.data,
  });
}

class PagedItemsResult {
  final String? error;
  bool get success => error == null;
  final List<ItemModel> items;
  final bool hasMore;
  final int currentPage;
  final int lastPage;

  const PagedItemsResult({
    this.error,
    this.items = const [],
    this.hasMore = false,
    this.currentPage = 1,
    this.lastPage = 1,
  });
}

class PagedResult<T> {
  final List<T> items;
  final int currentPage;
  final int lastPage;
  final String? error;
  bool get success => error == null;
  bool get hasMore => currentPage < lastPage;
  const PagedResult({
    this.items = const [],
    this.currentPage = 1,
    this.lastPage = 1,
    this.error,
  });
}

class UserProfileOverview {
  final UserModel user;
  final int totalReports;
  final int totalClaims;
  final int totalFoundReports;

  const UserProfileOverview({
    required this.user,
    this.totalReports = 0,
    this.totalClaims = 0,
    this.totalFoundReports = 0,
  });
}

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal() {
    _client = SessionClient(inner: http.Client(), onExpired: _expireSession);
  }

  late http.Client _client;
  final SessionStore _sessionStore = SessionStore();
  final ValueNotifier<bool> sessionExpired = ValueNotifier(false);

  @visibleForTesting
  void useClientForTesting(http.Client client) {
    _client.close();
    _client = SessionClient(inner: client, onExpired: _expireSession);
  }

  Future<void> _expireSession(String authorization) async {
    if (_token == null || authorization != 'Bearer $_token') return;
    await clearLocalSession();
    sessionExpired.value = true;
  }

  String? loginError;
  String? registerError;
  String? registerSuccessMessage;
  bool registerRequiresApproval = false;
  String? lastError;
  String? profileError;
  bool isConnectionError = false;
  int unreadNotificationCount = 0;
  String? _token;
  UserModel? _currentUser;

  String? get token => _token;
  UserModel? get currentUser => _currentUser;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final customUrl = prefs.getString('custom_api_base_url');
    if (customUrl != null && customUrl.isNotEmpty) {
      try {
        ApiEndpoints.setCustomBaseUrl(customUrl);
      } on FormatException {
        await prefs.remove('custom_api_base_url');
      }
    }
    final session = await _sessionStore.read();
    _token = session?['token'] as String?;
    _currentUser = session?['user'] is Map<String, dynamic>
        ? UserModel.fromJson(session!['user'])
        : null;

    if (_token != null) {
      await refreshCurrentUser();
    }
  }

  Future<http.Response> _getWithFallback(
    Uri primaryUri, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    try {
      return await _client
          .get(primaryUri, headers: _headers())
          .timeout(timeout);
    } catch (_) {
      if (!kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          !ApiEndpoints.hasCustomBaseUrl &&
          primaryUri.host == '10.0.2.2') {
        final localUri = primaryUri.replace(host: '127.0.0.1');
        final res = await _client
            .get(localUri, headers: _headers())
            .timeout(const Duration(seconds: 4));
        await setServerUrl('http://127.0.0.1:8000/api', preserveSession: true);
        return res;
      }
      rethrow;
    }
  }

  Future<void> refreshCurrentUser() async {
    if (_token == null) return;
    try {
      final response = await _getWithFallback(
        Uri.parse('${ApiEndpoints.baseUrl}/user'),
        timeout: const Duration(seconds: 5),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['data'] is Map<String, dynamic>) {
          final user = UserModel.fromJson(body['data']);
          await _saveAuthSession(_token!, user);
        }
      } else if (response.statusCode == 401) {
        await clearLocalSession();
      }
    } catch (_) {}
  }

  Future<void> setServerUrl(String? url, {bool preserveSession = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = ApiEndpoints.baseUrl;
    ApiEndpoints.setCustomBaseUrl(url);
    if (!preserveSession &&
        previous != ApiEndpoints.baseUrl &&
        _token != null) {
      await clearLocalSession();
    }
    if (ApiEndpoints.hasCustomBaseUrl) {
      await prefs.setString('custom_api_base_url', ApiEndpoints.baseUrl);
    } else {
      await prefs.remove('custom_api_base_url');
    }
  }

  Map<String, String> authHeaders() {
    return {
      'Accept': 'application/json',
      if (_token != null) 'Authorization': 'Bearer $_token',
    };
  }

  Map<String, String> _headers() {
    return {'Content-Type': 'application/json', ...authHeaders()};
  }

  Future<void> _saveAuthSession(String token, UserModel user) async {
    await _sessionStore.write(token, user.toJson());
    _token = token;
    _currentUser = user;
    sessionExpired.value = false;
  }

  Future<void> clearLocalSession() async {
    _token = null;
    _currentUser = null;
    unreadNotificationCount = 0;
    await _sessionStore.clear();
  }

  String _extractErrorMessage(String rawBody, String fallback) {
    try {
      final body = jsonDecode(rawBody);
      if (body is Map<String, dynamic>) {
        final errors = body['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final firstField = errors.values.first;
          if (firstField is List && firstField.isNotEmpty) {
            return firstField.first.toString();
          }
        }
        final message = body['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message;
        }
      }
    } catch (_) {}
    return fallback;
  }

  Future<String?> _authenticate({
    required String endpointPath,
    required String primaryUrl,
    required Map<String, dynamic> payload,
    required String validationFallback,
    required String actionLabel,
  }) async {
    isConnectionError = false;

    try {
      http.Response response;
      try {
        response = await _client
            .post(
              Uri.parse(primaryUrl),
              headers: _headers(),
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 6));
      } catch (primaryErr) {
        if (!kIsWeb &&
            defaultTargetPlatform == TargetPlatform.android &&
            !ApiEndpoints.hasCustomBaseUrl) {
          final localUrl = 'http://127.0.0.1:8000/api$endpointPath';
          response = await _client
              .post(
                Uri.parse(localUrl),
                headers: _headers(),
                body: jsonEncode(payload),
              )
              .timeout(const Duration(seconds: 3));
          await setServerUrl(
            'http://127.0.0.1:8000/api',
            preserveSession: true,
          );
        } else {
          rethrow;
        }
      }

      if (response.statusCode == 422 || response.statusCode == 401) {
        return _extractErrorMessage(response.body, validationFallback);
      }

      if (response.statusCode == 403 || response.statusCode == 429) {
        return _extractErrorMessage(
          response.body,
          'Akses ditolak atau terlalu banyak percobaan.',
        );
      }

      if (response.statusCode != 200 && response.statusCode != 201) {
        return 'Terjadi kesalahan pada server (${response.statusCode}). Silakan coba lagi.';
      }

      final body = jsonDecode(response.body);
      final requiresApproval = body['requires_approval'] == true;
      final token = body['data']?['token'];
      final userJson = body['data']?['user'];

      if (requiresApproval) {
        registerRequiresApproval = true;
        registerSuccessMessage = body['message'] ?? 'Pendaftaran berhasil. Akun Anda menunggu persetujuan Admin sebelum dapat login.';
        return null;
      }

      if (token is! String ||
          token.isEmpty ||
          userJson is! Map<String, dynamic>) {
        return 'Respons $actionLabel tidak valid.';
      }

      await _saveAuthSession(token, UserModel.fromJson(userJson));
      return null;
    } on TimeoutException {
      isConnectionError = true;
      return 'Koneksi ke server timeout. Silakan coba lagi atau hubungi pengelola.';
    } catch (e) {
      debugPrint('$actionLabel ERROR: $e');
      isConnectionError = true;
      return 'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';
    }
  }

  // Auth: Login (tanpa fallback mock)
  Future<bool> login(String email, String password) async {
    loginError = await _authenticate(
      endpointPath: '/login',
      primaryUrl: ApiEndpoints.login,
      payload: {'email': email, 'password': password},
      validationFallback: 'Email atau password salah.',
      actionLabel: 'login',
    );
    return loginError == null;
  }

  // Auth: Register (menunggu persetujuan Admin; tidak langsung login)
  Future<bool> register(
    String name,
    String email,
    String password,
    String? phone,
  ) async {
    registerRequiresApproval = false;
    registerSuccessMessage = null;
    registerError = await _authenticate(
      endpointPath: '/register',
      primaryUrl: ApiEndpoints.register,
      payload: {
        'name': name,
        'email': email,
        'password': password,
        'phone_number': phone,
      },
      validationFallback:
          'Data pendaftaran tidak valid. Periksa kembali isian Anda.',
      actionLabel: 'pendaftaran',
    );
    return registerError == null;
  }

  // Auth: Logout
  Future<void> logout() async {
    try {
      await _client
          .post(Uri.parse(ApiEndpoints.logout), headers: _headers())
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
    await clearLocalSession();
  }

  // Master Data: Categories & Locations
  Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await _getWithFallback(
        Uri.parse(ApiEndpoints.categories),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = body['data'] as List? ?? [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(CategoryModel.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<List<LocationModel>> getLocations() async {
    try {
      final response = await _getWithFallback(
        Uri.parse(ApiEndpoints.locations),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = body['data'] as List? ?? [];
        return list
            .whereType<Map<String, dynamic>>()
            .map(LocationModel.fromJson)
            .toList();
      }
    } catch (_) {}
    return [];
  }

  // Get Home Feed
  Future<Map<String, List<ItemModel>>> getHomeFeed() async {
    lastError = null;
    try {
      final response = await _getWithFallback(Uri.parse(ApiEndpoints.homeFeed));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final lostJson = body['data']['recent_lost'] as List? ?? [];
        final foundJson = body['data']['recent_found'] as List? ?? [];

        return {
          'lost': lostJson
              .whereType<Map<String, dynamic>>()
              .map(ItemModel.fromJson)
              .toList(),
          'found': foundJson
              .whereType<Map<String, dynamic>>()
              .map(ItemModel.fromJson)
              .toList(),
        };
      }
      lastError = _extractErrorMessage(response.body, 'Gagal memuat beranda.');
    } catch (_) {
      lastError =
          'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';
    }
    return {'lost': [], 'found': []};
  }

  // Search & Filter Items (Paginated)
  Future<PagedItemsResult> getItemsPaged({
    String? search,
    String? type,
    String? status,
    int? categoryId,
    int? locationId,
    int page = 1,
  }) async {
    lastError = null;
    try {
      final queryParams = <String, String>{'page': page.toString()};
      if (search != null && search.isNotEmpty) queryParams['search'] = search;
      if (type != null && type != 'semua') queryParams['type'] = type;
      if (status != null && status != 'semua') queryParams['status'] = status;
      if (categoryId != null && categoryId > 0) {
        queryParams['category_id'] = categoryId.toString();
      }
      if (locationId != null) {
        queryParams['location_id'] = locationId.toString();
      }

      final uri = Uri.parse(ApiEndpoints.items)
          .replace(queryParameters: queryParams);
      final response = await _getWithFallback(uri);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final pageObj = body['data'];
        final list = pageObj is Map<String, dynamic>
            ? (pageObj['data'] as List? ?? [])
            : const [];
        final currentPage = pageObj is Map<String, dynamic>
            ? (pageObj['current_page'] as int? ?? page)
            : page;
        final lastPage = pageObj is Map<String, dynamic>
            ? (pageObj['last_page'] as int? ?? 1)
            : 1;

        return PagedItemsResult(
          items: list
              .whereType<Map<String, dynamic>>()
              .map(ItemModel.fromJson)
              .toList(),
          currentPage: currentPage,
          lastPage: lastPage,
          hasMore: currentPage < lastPage,
        );
      }
      lastError = _extractErrorMessage(
        response.body,
        'Gagal memuat daftar barang.',
      );
    } catch (_) {
      lastError =
          'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.';
    }
    return PagedItemsResult(error: lastError ?? 'Gagal memuat daftar barang.');
  }

  Future<List<ItemModel>> getItems({
    String? search,
    String? type,
    String? status,
    int? categoryId,
    int? locationId,
  }) async {
    final res = await getItemsPaged(
      search: search,
      type: type,
      status: status,
      categoryId: categoryId,
      locationId: locationId,
      page: 1,
    );
    return res.items;
  }

  // Create Item Report (tanpa fallback mock, mendukung hingga 5 foto)
  Future<ApiActionResult<ItemModel>> createReport({
    required String title,
    required String type,
    required int categoryId,
    required int locationId,
    required String incidentDate,
    String? description,
    String? specificLocation,
    bool isEntrusted = false,
    Uint8List? imageBytes,
    String? imageName,
    List<PickedPhoto>? photos,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndpoints.items),
      );
      request.headers.addAll(authHeaders());

      request.fields['title'] = title;
      request.fields['type'] = type;
      request.fields['category_id'] = categoryId.toString();
      request.fields['location_id'] = locationId.toString();
      request.fields['incident_date'] = incidentDate;
      if (isEntrusted) {
        request.fields['is_entrusted'] = '1';
      }
      if (description != null && description.isNotEmpty) {
        request.fields['description'] = description;
      }
      if (specificLocation != null && specificLocation.isNotEmpty) {
        request.fields['specific_location'] = specificLocation;
      }

      final uploadPhotos = <PickedPhoto>[
        if (photos != null) ...photos.take(5),
        if ((photos == null || photos.isEmpty) &&
            imageBytes != null &&
            imageBytes.isNotEmpty)
          PickedPhoto(bytes: imageBytes, name: imageName ?? 'laporan.jpg'),
      ];

      for (final photo in uploadPhotos) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'photos[]',
            photo.bytes,
            filename: photo.name,
          ),
        );
      }

      final streamedResponse = await _client
          .send(request)
          .timeout(const Duration(seconds: 12));
      final respBody = await streamedResponse.stream.bytesToString();
      final decoded = jsonDecode(respBody);

      if (streamedResponse.statusCode == 201 ||
          streamedResponse.statusCode == 200) {
        final data = decoded['data'];
        return ApiActionResult(
          success: true,
          message: decoded['message'] ?? 'Laporan berhasil diterbitkan.',
          data: data is Map<String, dynamic> ? ItemModel.fromJson(data) : null,
        );
      }

      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          respBody,
          'Gagal menerbitkan laporan (${streamedResponse.statusCode}).',
        ),
      );
    } on TimeoutException {
      return const ApiActionResult(
        success: false,
        message: 'Koneksi timeout saat mengirim laporan.',
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Gagal terhubung ke server untuk mengirim laporan.',
      );
    }
  }

  // Update Item Report (hanya milik sendiri/petugas yang ditugaskan saat status aktif)
  Future<ApiActionResult<ItemModel>> updateItem({
    required int itemId,
    required String title,
    String? description,
    String? specificLocation,
  }) async {
    try {
      final response = await _client
          .put(
            Uri.parse(ApiEndpoints.itemDetail(itemId)),
            headers: _headers(),
            body: jsonEncode({
              'title': title,
              'description': description,
              'specific_location': specificLocation,
            }),
          )
          .timeout(const Duration(seconds: 6));

      final decoded = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = decoded['data'];
        return ApiActionResult(
          success: true,
          message: decoded['message'] ?? 'Laporan berhasil diperbarui.',
          data: data is Map<String, dynamic> ? ItemModel.fromJson(data) : null,
        );
      }

      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal memperbarui laporan.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Delete Item Report (hanya milik sendiri atau admin)
  Future<ApiActionResult<void>> deleteItem(int itemId) async {
    try {
      final response = await _client
          .delete(
            Uri.parse(ApiEndpoints.itemDetail(itemId)),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 6));

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Laporan berhasil dihapus.',
        );
      }
      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal menghapus laporan.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Get Item Detail
  Future<ItemModel?> getItemDetail(int itemId) async {
    try {
      final response = await _getWithFallback(
        Uri.parse(ApiEndpoints.itemDetail(itemId)),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          return ItemModel.fromJson(data);
        }
      }
    } catch (_) {}
    return null;
  }

  // Submit Claim (Barang Ditemukan)
  Future<ApiActionResult<ClaimModel>> submitClaim({
    required int itemId,
    required String proofDescription,
    Uint8List? proofImageBytes,
    String? proofImageName,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndpoints.claimItem(itemId)),
      );
      request.headers.addAll(authHeaders());
      request.fields['proof_description'] = proofDescription;

      if (proofImageBytes != null && proofImageBytes.isNotEmpty) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'proof_image',
            proofImageBytes,
            filename: proofImageName ?? 'bukti_klaim.jpg',
          ),
        );
      }

      final streamedResponse = await _client
          .send(request)
          .timeout(const Duration(seconds: 12));
      final respBody = await streamedResponse.stream.bytesToString();
      final decoded = jsonDecode(respBody);

      if (streamedResponse.statusCode == 201 ||
          streamedResponse.statusCode == 200) {
        final claimData = decoded['data'];
        return ApiActionResult(
          success: true,
          message: decoded['message'] ?? 'Pengajuan klaim berhasil dikirim.',
          data: claimData is Map<String, dynamic>
              ? ClaimModel.fromJson(claimData)
              : null,
        );
      }

      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(respBody, 'Gagal mengajukan klaim.'),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Gagal terhubung ke server untuk mengirim klaim.',
      );
    }
  }

  // Decide Claim (Setujui / Tolak)
  Future<ApiActionResult<ClaimModel>> updateClaimStatus({
    required int claimId,
    required String status,
    String? notes,
  }) async {
    try {
      final response = await _client
          .patch(
            Uri.parse(ApiEndpoints.updateClaimStatus(claimId)),
            headers: _headers(),
            body: jsonEncode({
              'status': status,
              if (notes != null && notes.isNotEmpty) 'notes': notes,
            }),
          )
          .timeout(const Duration(seconds: 6));

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final claimJson = body['data'];
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Status klaim berhasil diperbarui.',
          data: claimJson is Map<String, dynamic>
              ? ClaimModel.fromJson(claimJson)
              : null,
        );
      }
      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal memperbarui status klaim.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Cancel Claim
  Future<ApiActionResult<ClaimModel>> cancelClaim(int claimId) async {
    try {
      final response = await _client
          .patch(
            Uri.parse(ApiEndpoints.cancelClaim(claimId)),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 6));
      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = body['data'];
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Klaim berhasil dibatalkan.',
          data: data is Map<String, dynamic> ? ClaimModel.fromJson(data) : null,
        );
      }
      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal membatalkan klaim.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Submit Found Report ("Saya Menemukan Barang Ini" untuk Barang Hilang)
  Future<ApiActionResult<FoundReportModel>> submitFoundReport({
    required int itemId,
    required String foundLocation,
    required String foundDate,
    required String description,
    Uint8List? proofImageBytes,
    String? proofImageName,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndpoints.foundReports(itemId)),
      );
      request.headers.addAll(authHeaders());
      request.fields['found_location'] = foundLocation;
      request.fields['found_date'] = foundDate;
      request.fields['description'] = description;

      if (proofImageBytes != null && proofImageBytes.isNotEmpty) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'proof_image',
            proofImageBytes,
            filename: proofImageName ?? 'bukti_temuan.jpg',
          ),
        );
      }

      final streamedResponse = await _client
          .send(request)
          .timeout(const Duration(seconds: 12));
      final respBody = await streamedResponse.stream.bytesToString();
      final decoded = jsonDecode(respBody);

      if (streamedResponse.statusCode == 201 ||
          streamedResponse.statusCode == 200) {
        final data = decoded['data'];
        return ApiActionResult(
          success: true,
          message: decoded['message'] ?? 'Informasi temuan berhasil dikirim.',
          data: data is Map<String, dynamic>
              ? FoundReportModel.fromJson(data)
              : null,
        );
      }

      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          respBody,
          'Gagal mengirim informasi temuan.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Decide Found Report (Konfirmasi Cocok / Tolak)
  Future<ApiActionResult<FoundReportModel>> updateFoundReportStatus({
    required int foundReportId,
    required String status,
    String? notes,
  }) async {
    try {
      final response = await _client
          .patch(
            Uri.parse(ApiEndpoints.updateFoundReportStatus(foundReportId)),
            headers: _headers(),
            body: jsonEncode({
              'status': status,
              if (notes != null && notes.isNotEmpty) 'notes': notes,
            }),
          )
          .timeout(const Duration(seconds: 6));

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = body['data'];
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Status temuan berhasil diperbarui.',
          data: data is Map<String, dynamic>
              ? FoundReportModel.fromJson(data)
              : null,
        );
      }
      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal memperbarui status temuan.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Cancel Found Report
  Future<ApiActionResult<FoundReportModel>> cancelFoundReport(
    int foundReportId,
  ) async {
    try {
      final response = await _client
          .patch(
            Uri.parse(ApiEndpoints.cancelFoundReport(foundReportId)),
            headers: _headers(),
          )
          .timeout(const Duration(seconds: 6));
      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = body['data'];
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Laporan temuan dibatalkan.',
          data: data is Map<String, dynamic>
              ? FoundReportModel.fromJson(data)
              : null,
        );
      }
      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal membatalkan laporan temuan.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  // Close Item (hanya setelah serah terima fisik)
  Future<ApiActionResult<ItemModel>> closeItem(
    int itemId, {
    String? notes,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse(ApiEndpoints.closeItem(itemId)),
            headers: _headers(),
            body: jsonEncode({
              if (notes != null && notes.isNotEmpty) 'notes': notes,
            }),
          )
          .timeout(const Duration(seconds: 6));

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        final data = body['data'];
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Laporan berhasil ditutup.',
          data: data is Map<String, dynamic> ? ItemModel.fromJson(data) : null,
        );
      }
      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(response.body, 'Gagal menutup laporan.'),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  Future<PagedResult<T>> _getPage<T>(
    String endpoint,
    T Function(Map<String, dynamic>) decode, {
    int page = 1,
  }) async {
    try {
      final response = await _getWithFallback(
        Uri.parse(endpoint).replace(queryParameters: {'page': '$page'}),
      );
      if (response.statusCode != 200) {
        return PagedResult(
          error: _extractErrorMessage(
            response.body,
            'Gagal memuat data. Silakan coba lagi.',
          ),
        );
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final meta = body['meta'] as Map<String, dynamic>?;
      return PagedResult(
        items: (body['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map(decode)
            .toList(),
        currentPage: meta?['current_page'] as int? ?? page,
        lastPage: meta?['last_page'] as int? ?? page,
      );
    } catch (_) {
      return PagedResult(
        error:
            'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  Future<PagedResult<ItemModel>> getMyReportsPage({int page = 1}) =>
      _getPage(ApiEndpoints.myReports, ItemModel.fromJson, page: page);
  Future<PagedResult<ClaimModel>> getMyClaimsPage({int page = 1}) =>
      _getPage(ApiEndpoints.myClaims, ClaimModel.fromJson, page: page);
  Future<PagedResult<FoundReportModel>> getMyFoundReportsPage({int page = 1}) =>
      _getPage(
        ApiEndpoints.myFoundReports,
        FoundReportModel.fromJson,
        page: page,
      );

  Future<List<ItemModel>> getMyReports() async =>
      (await getMyReportsPage()).items;
  Future<List<ClaimModel>> getMyClaims() async =>
      (await getMyClaimsPage()).items;
  Future<List<FoundReportModel>> getMyFoundReports() async =>
      (await getMyFoundReportsPage()).items;

  // Profile & Change Password
  Future<UserProfileOverview?> getProfile() async {
    profileError = null;
    if (_token == null) return null;
    try {
      final response = await _getWithFallback(
        Uri.parse(ApiEndpoints.userProfile),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          final user = UserModel.fromJson(data);
          await _saveAuthSession(_token!, user);
          final stats = data['stats'] is Map<String, dynamic>
              ? data['stats'] as Map<String, dynamic>
              : const <String, dynamic>{};
          return UserProfileOverview(
            user: user,
            totalReports: stats['total_reports'] ?? 0,
            totalClaims: stats['total_claims'] ?? 0,
            totalFoundReports: stats['total_found_reports'] ?? 0,
          );
        }
      }
      profileError = _extractErrorMessage(
        response.body,
        'Gagal memuat profil.',
      );
    } catch (_) {
      profileError = 'Tidak dapat terhubung ke server.';
    }
    return null;
  }

  Future<ApiActionResult<UserModel>> updateProfile({
    required String name,
    String? phoneNumber,
    Uint8List? avatarBytes,
    String? avatarName,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndpoints.userProfile),
      );
      request.headers.addAll(authHeaders());
      request.fields['name'] = name;
      request.fields['phone_number'] = phoneNumber ?? '';

      if (avatarBytes != null && avatarBytes.isNotEmpty) {
        request.files.add(
          http.MultipartFile.fromBytes(
            'avatar',
            avatarBytes,
            filename: avatarName ?? 'avatar.jpg',
          ),
        );
      }

      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 12));
      final respBody = await streamed.stream.bytesToString();
      final decoded = jsonDecode(respBody);

      if (streamed.statusCode == 200 &&
          decoded['data'] is Map<String, dynamic>) {
        final updated = UserModel.fromJson(decoded['data']);
        if (_token != null) {
          await _saveAuthSession(_token!, updated);
        } else {
          _currentUser = updated;
        }
        return ApiActionResult(
          success: true,
          message: decoded['message'] ?? 'Profil berhasil diperbarui.',
          data: updated,
        );
      }

      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(respBody, 'Gagal memperbarui profil.'),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  Future<ApiActionResult<void>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      final response = await _client
          .post(
            Uri.parse(ApiEndpoints.changePassword),
            headers: _headers(),
            body: jsonEncode({
              'current_password': currentPassword,
              'password': newPassword,
              'password_confirmation': confirmPassword,
            }),
          )
          .timeout(const Duration(seconds: 8));

      final body = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return ApiActionResult(
          success: true,
          message: body['message'] ?? 'Password berhasil diperbarui.',
        );
      }

      return ApiActionResult(
        success: false,
        message: _extractErrorMessage(
          response.body,
          'Gagal mengubah password.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  Future<PagedResult<NotificationModel>> getNotificationsPage({int page = 1}) =>
      _getPage(
        ApiEndpoints.notifications,
        NotificationModel.fromJson,
        page: page,
      );

  Future<List<NotificationModel>> getNotifications() async =>
      (await getNotificationsPage()).items;

  Future<int> fetchUnreadNotificationCount() async {
    if (_token == null) {
      unreadNotificationCount = 0;
      return 0;
    }
    try {
      final response = await _getWithFallback(
        Uri.parse('${ApiEndpoints.notifications}/unread-count'),
      );
      if (response.statusCode == 200) {
        unreadNotificationCount =
            (jsonDecode(response.body)['unread_count'] as int?) ?? 0;
      }
    } catch (_) {}
    return unreadNotificationCount;
  }

  Future<ApiActionResult<void>> requestPasswordReset(String email) async {
    try {
      final response = await _client.post(
        Uri.parse('${ApiEndpoints.baseUrl}/forgot-password'),
        headers: _headers(),
        body: jsonEncode({'email': email.trim()}),
      );
      return ApiActionResult(
        success: response.statusCode == 200,
        message: _extractErrorMessage(
          response.body,
          'Gagal meminta tautan pemulihan. Silakan coba lagi.',
        ),
      );
    } catch (_) {
      return const ApiActionResult(
        success: false,
        message: 'Tidak dapat terhubung ke server.',
      );
    }
  }

  Future<bool> markNotificationRead(int id) async {
    try {
      final response = await _client
          .put(Uri.parse(ApiEndpoints.markNotifRead(id)), headers: _headers())
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        if (unreadNotificationCount > 0) unreadNotificationCount--;
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> markAllNotificationsRead() async {
    try {
      final response = await _client
          .put(Uri.parse(ApiEndpoints.markAllNotifRead), headers: _headers())
          .timeout(const Duration(seconds: 6));
      if (response.statusCode == 200) {
        unreadNotificationCount = 0;
        return true;
      }
    } catch (_) {}
    return false;
  }
}

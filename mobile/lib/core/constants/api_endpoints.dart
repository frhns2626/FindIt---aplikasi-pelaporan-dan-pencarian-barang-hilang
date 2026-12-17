import 'package:flutter/foundation.dart';

class ApiEndpoints {
  static String? _customBaseUrl;
  static const _configuredUrl = String.fromEnvironment('API_BASE_URL');

  static bool get isConfigured =>
      !kReleaseMode ||
      (kIsWeb && Uri.base.scheme == 'https') ||
      Uri.tryParse(_configuredUrl)?.scheme == 'https';

  static String get defaultBaseUrl {
    if (_configuredUrl.isNotEmpty) return _normalize(_configuredUrl);
    if (kIsWeb && Uri.base.scheme == 'https') {
      return Uri.base.resolve('/api').toString();
    }
    if (kReleaseMode) return 'https://localhost/api';
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty && host != 'localhost' && host != '127.0.0.1') {
        return 'http://$host:8000/api';
      }
      return 'http://127.0.0.1:8000/api';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api';
    }

    return 'http://127.0.0.1:8000/api';
  }

  static bool get hasCustomBaseUrl =>
      _customBaseUrl != null && _customBaseUrl!.isNotEmpty;

  static String get baseUrl =>
      hasCustomBaseUrl ? _customBaseUrl! : defaultBaseUrl;

  static void setCustomBaseUrl(String? url) {
    if (url == null || url.trim().isEmpty) {
      _customBaseUrl = null;
      return;
    }
    _customBaseUrl = _normalize(url);
  }

  static String _normalize(String url) {
    var normalized = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!normalized.contains('://')) normalized = 'http://$normalized';
    final uri = Uri.tryParse(normalized);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !['http', 'https'].contains(uri.scheme) ||
        (kReleaseMode && uri.scheme != 'https')) {
      throw const FormatException(
        'Gunakan URL server yang valid. Aplikasi rilis memerlukan HTTPS.',
      );
    }
    return normalized.endsWith('/api') ? normalized : '$normalized/api';
  }

  static String get login => '$baseUrl/login';
  static String get register => '$baseUrl/register';
  static String get logout => '$baseUrl/logout';
  static String get userProfile => '$baseUrl/user/profile';
  static String get changePassword => '$baseUrl/user/change-password';

  static String get categories => '$baseUrl/categories';
  static String get locations => '$baseUrl/locations';

  static String get homeFeed => '$baseUrl/items/home-feed';
  static String get items => '$baseUrl/items';
  static String itemDetail(int id) => '$baseUrl/items/$id';
  static String closeItem(int id) => '$baseUrl/items/$id/close';

  static String claimItem(int id) => '$baseUrl/items/$id/claims';
  static String updateClaimStatus(int claimId) =>
      '$baseUrl/claims/$claimId/status';
  static String cancelClaim(int claimId) => '$baseUrl/claims/$claimId/cancel';

  static String foundReports(int itemId) =>
      '$baseUrl/items/$itemId/found-reports';
  static String updateFoundReportStatus(int id) =>
      '$baseUrl/found-reports/$id/status';
  static String cancelFoundReport(int id) =>
      '$baseUrl/found-reports/$id/cancel';

  static String get myReports => '$baseUrl/user/my-reports';
  static String get myClaims => '$baseUrl/user/my-claims';
  static String get myFoundReports => '$baseUrl/user/my-found-reports';

  static String get notifications => '$baseUrl/notifications';
  static String markNotifRead(int id) => '$baseUrl/notifications/$id/read';
  static String get markAllNotifRead => '$baseUrl/notifications/read-all';
}

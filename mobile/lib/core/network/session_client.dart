import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// All API requests, including multipart uploads, share session invalidation.
class SessionClient extends http.BaseClient {
  final http.Client inner;
  final Future<void> Function(String authorization) onExpired;

  SessionClient({required this.inner, required this.onExpired});

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await inner
        .send(request)
        .timeout(const Duration(seconds: 15));
    final bytes = await response.stream.toBytes().timeout(
      const Duration(seconds: 20),
    );
    var inactive = false;
    if (response.statusCode == 403) {
      try {
        final body = jsonDecode(utf8.decode(bytes));
        inactive = body is Map && body['code'] == 'account_inactive';
      } catch (_) {}
    }
    // Policy denials (403) alone do not invalidate an otherwise valid session.
    if (request.headers.keys.any(
          (key) => key.toLowerCase() == 'authorization',
        ) &&
        (response.statusCode == 401 || inactive)) {
      final authorization = request.headers.entries
          .firstWhere((entry) => entry.key.toLowerCase() == 'authorization')
          .value;
      await onExpired(authorization);
    }
    return http.StreamedResponse(
      Stream.value(bytes),
      response.statusCode,
      headers: response.headers,
      contentLength: bytes.length,
      request: response.request,
      reasonPhrase: response.reasonPhrase,
      isRedirect: response.isRedirect,
      persistentConnection: response.persistentConnection,
    );
  }

  @override
  void close() => inner.close();
}

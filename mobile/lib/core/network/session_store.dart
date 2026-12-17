import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStore {
  static const _key = 'findit_auth_session';
  final FlutterSecureStorage storage;
  Map<String, dynamic>? _webSession;

  SessionStore({
    this.storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ),
  });

  Future<Map<String, dynamic>?> read() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      if (kIsWeb) return _webSession;
      final saved = await storage.read(key: _key);
      if (saved != null) return jsonDecode(saved) as Map<String, dynamic>;
      final token = prefs.getString('auth_token');
      final user = prefs.getString('current_user');
      if (token != null && user != null) {
        final session = <String, dynamic>{
          'token': token,
          'user': jsonDecode(user),
        };
        await storage.write(key: _key, value: jsonEncode(session));
        return session;
      }
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } on FormatException {
      await clear();
      return null;
    } finally {
      await prefs.remove('auth_token');
      await prefs.remove('current_user');
    }
  }

  Future<void> write(String token, Map<String, dynamic> user) async {
    final session = <String, dynamic>{'token': token, 'user': user};
    if (kIsWeb) {
      _webSession = session;
    } else {
      await storage.write(key: _key, value: jsonEncode(session));
    }
  }

  Future<void> clear() async {
    _webSession = null;
    if (!kIsWeb) {
      try {
        await storage.delete(key: _key);
      } on MissingPluginException {
        // No session was persisted if the plugin was unavailable.
      } on PlatformException {
        // The in-memory session is still removed; the server invalidates rejected tokens.
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('current_user');
  }
}

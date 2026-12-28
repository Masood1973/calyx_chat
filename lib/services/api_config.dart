import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiConfig {
  ApiConfig._();

  static const String _prefKey = 'calyx_server_url';
  static String? _customBaseUrl;

  static String get baseUrl {
    if (_customBaseUrl != null && _customBaseUrl!.isNotEmpty) {
      return _customBaseUrl!;
    }
    return defaultBaseUrl;
  }

  static String get defaultBaseUrl {
    const String envUrl = String.fromEnvironment('CALYX_API_URL');
    if (envUrl.isNotEmpty) return envUrl;
    if (kIsWeb) {
      final String host = Uri.base.host;
      if (host.isNotEmpty && Uri.base.port != 8080) {
        return Uri.base.origin;
      }
      if (host.isNotEmpty && host != 'localhost') {
        return 'http://$host:3001';
      }
    }
    return 'http://127.0.0.1:3001';
  }

  static String normalizeUrl(String raw) {
    String val = raw.trim();
    if (val.isEmpty) return '';
    if (!val.startsWith('http://') && !val.startsWith('https://')) {
      val = 'http://$val';
    }
    final Uri? parsed = Uri.tryParse(val);
    if (parsed != null && parsed.host.isNotEmpty && !parsed.hasPort) {
      val = '${parsed.scheme}://${parsed.host}:3001';
    }
    return val.replaceAll(RegExp(r'/+$'), '');
  }

  static Future<void> loadFromPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? saved = prefs.getString(_prefKey);
      if (saved != null && saved.trim().isNotEmpty) {
        _customBaseUrl = normalizeUrl(saved);
      }
    } catch (_) {}
  }

  static Future<void> setServerUrl(String raw) async {
    final String normalized = normalizeUrl(raw);
    _customBaseUrl = normalized.isEmpty ? null : normalized;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      if (normalized.isEmpty) {
        await prefs.remove(_prefKey);
      } else {
        await prefs.setString(_prefKey, normalized);
      }
    } catch (_) {}
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/calyx_models.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AuthResult {
  const AuthResult({required this.token, required this.user});

  final String token;
  final UserAccount user;
}

class AuthService {
  AuthService({String? baseUrl, http.Client? client})
    : baseUrl = baseUrl ?? _resolveDefaultBaseUrl(),
      _client = client ?? http.Client();

  static String _resolveDefaultBaseUrl() {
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

  final String baseUrl;
  final http.Client _client;

  Future<AuthResult> signUp({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/signup',
      body: <String, dynamic>{
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    return AuthResult(
      token: json['token'] as String,
      user: UserAccount.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<AuthResult> login({
    required String phone,
    required String password,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/login',
      body: <String, dynamic>{'phone': phone.trim(), 'password': password},
    );
    return AuthResult(
      token: json['token'] as String,
      user: UserAccount.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<String> requestOtp(String phone) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/request-otp',
      body: <String, dynamic>{'phone': phone.trim()},
    );
    return json['demoOtp'] as String? ?? '';
  }

  Future<AuthResult> verifyOtpLogin({
    required String phone,
    required String otp,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/verify-otp',
      body: <String, dynamic>{'phone': phone.trim(), 'otp': otp.trim()},
    );
    if (json['token'] == null || json['user'] == null) {
      throw const AuthException(
        'Mobile number verified, but no account found. Please Sign Up first.',
      );
    }
    return AuthResult(
      token: json['token'] as String,
      user: UserAccount.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<UserAccount> fetchMe(String token) async {
    final http.Response response;
    try {
      response = await _client
          .get(
            Uri.parse('$baseUrl/api/auth/me'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const AuthException(
        'Auth server timed out. Make sure it is running on http://localhost:3001',
      );
    } catch (_) {
      throw AuthException(
        'Cannot reach auth server at $baseUrl. Start it with: dart run server/auth_server.dart',
      );
    }

    final Map<String, dynamic> json = _decodeBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
    }
    throw AuthException(
      json['error'] as String? ?? 'Session expired. Please log in again.',
    );
  }

  Future<UserAccount> updateProfile(
    String token, {
    String? name,
    String? handle,
    String? bio,
    String? avatarUrl,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .patch(
            Uri.parse('$baseUrl/api/auth/me'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              if (name != null) 'name': name,
              if (handle != null) 'handle': handle,
              if (bio != null) 'bio': bio,
              if (avatarUrl != null) 'avatarUrl': avatarUrl,
            }),
          )
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const AuthException(
        'Auth server timed out. Make sure it is running.',
      );
    } catch (_) {
      throw AuthException('Cannot reach auth server at $baseUrl.');
    }

    final Map<String, dynamic> json = _decodeBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
    }
    throw AuthException(
      json['error'] as String? ?? 'Failed to update profile.',
    );
  }

  Future<void> logout(String token) async {
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/api/auth/logout'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Clear local session even if server is offline
    }
  }

  Future<Map<String, dynamic>> _post(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl$path'),
            headers: <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw AuthException(
        'Auth server timed out at $baseUrl. Make sure it is running.',
      );
    } catch (_) {
      throw AuthException(
        'Cannot reach auth server at $baseUrl. Run: dart run server/auth_server.dart',
      );
    }

    final Map<String, dynamic> json = _decodeBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return json;
    }
    throw AuthException(
      json['error'] as String? ??
          'Authentication failed (${response.statusCode})',
    );
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  void dispose() {
    _client.close();
  }
}

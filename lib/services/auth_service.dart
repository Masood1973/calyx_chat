import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/calyx_models.dart';
import 'api_config.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.requiresTwoStep = false});

  final String message;
  final bool requiresTwoStep;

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
    : _explicitBaseUrl = baseUrl,
      _client = client ?? http.Client();

  final String? _explicitBaseUrl;
  String get baseUrl => _explicitBaseUrl ?? ApiConfig.baseUrl;
  final http.Client _client;

  Future<AuthResult> signUp({
    required String name,
    required String phone,
    required String email,
    required String password,
    bool isLiveSignup = false,
    String? dob,
    String? region,
    String? cnic,
    String? mobileOtp,
    String? emailOtp,
    String? liveUsername,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/signup',
      body: <String, dynamic>{
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'password': password,
        if (isLiveSignup) 'isLiveSignup': true,
        if (dob != null && dob.trim().isNotEmpty) 'dob': dob.trim(),
        if (region != null && region.trim().isNotEmpty) 'region': region.trim(),
        if (cnic != null && cnic.trim().isNotEmpty) 'cnic': cnic.trim(),
        if (mobileOtp != null && mobileOtp.trim().isNotEmpty)
          'mobileOtp': mobileOtp.trim(),
        if (emailOtp != null && emailOtp.trim().isNotEmpty)
          'emailOtp': emailOtp.trim(),
        if (liveUsername != null && liveUsername.trim().isNotEmpty)
          'liveUsername': liveUsername.trim(),
      },
    );
    return AuthResult(
      token: json['token'] as String,
      user: UserAccount.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<Map<String, String>> requestLiveSignupOtp({
    required String phone,
    required String email,
    String? cnic,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/request-live-otp',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'email': email.trim(),
        if (cnic != null && cnic.trim().isNotEmpty) 'cnic': cnic.trim(),
      },
    );
    return <String, String>{
      'mobileOtp': json['demoMobileOtp'] as String? ?? '',
      'emailOtp': json['demoEmailOtp'] as String? ?? '',
    };
  }

  Future<AuthResult> login({
    required String phone,
    required String password,
    String? twoStepPin,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/login',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'password': password,
        if (twoStepPin != null && twoStepPin.trim().isNotEmpty)
          'twoStepPin': twoStepPin.trim(),
      },
    );
    if (json['requiresTwoStep'] == true) {
      throw AuthException(
        json['message'] as String? ??
            'Enter your 6-digit Two-Step Verification PIN',
        requiresTwoStep: true,
      );
    }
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
    String? twoStepPin,
  }) async {
    final Map<String, dynamic> json = await _post(
      '/api/auth/verify-otp',
      body: <String, dynamic>{
        'phone': phone.trim(),
        'otp': otp.trim(),
        if (twoStepPin != null && twoStepPin.trim().isNotEmpty)
          'twoStepPin': twoStepPin.trim(),
      },
    );
    if (json['requiresTwoStep'] == true) {
      throw AuthException(
        json['message'] as String? ??
            'Enter your 6-digit Two-Step Verification PIN',
        requiresTwoStep: true,
      );
    }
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

  Future<void> deleteMe(String token) async {
    final http.Response response;
    try {
      response = await _client
          .delete(
            Uri.parse('$baseUrl/api/auth/me'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw AuthException('Auth server timed out at $baseUrl.');
    } catch (_) {
      throw AuthException('Cannot reach auth server at $baseUrl.');
    }

    final Map<String, dynamic> json = _decodeBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw AuthException(
      json['error'] as String? ?? 'Failed to delete account.',
    );
  }

  Future<UserAccount> updateTwoStep(
    String token, {
    required bool enabled,
    String? pin,
    String? currentPin,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$baseUrl/api/auth/2fa'),
            headers: <String, String>{
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'enabled': enabled,
              if (pin != null) 'pin': pin.trim(),
              if (currentPin != null) 'currentPin': currentPin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw AuthException('Auth server timed out at $baseUrl.');
    } catch (_) {
      throw AuthException('Cannot reach auth server at $baseUrl.');
    }

    final Map<String, dynamic> json = _decodeBody(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
    }
    throw AuthException(
      json['error'] as String? ?? 'Failed to update Two-Step Verification.',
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

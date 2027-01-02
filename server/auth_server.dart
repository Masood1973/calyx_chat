import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Lightweight local authentication server for CalyxChat.
/// Uses only Dart's standard library so it runs with:
///   dart run server/auth_server.dart
///
/// Endpoints:
///   GET  /api/health
///   POST /api/auth/signup  { name, email, password }
///   POST /api/auth/login   { email, password }
///   GET  /api/auth/me      (Authorization: Bearer <token>)
///   POST /api/auth/logout  (Authorization: Bearer <token>)
Future<void> main(List<String> args) async {
  final int port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 3001;
  final Directory dataDir = Directory('server/data');
  if (!dataDir.existsSync()) {
    dataDir.createSync(recursive: true);
  }

  final _AuthStorage storage = _AuthStorage(
    usersFile: File('${dataDir.path}/users.json'),
    sessionsFile: File('${dataDir.path}/sessions.json'),
    conversationsFile: File('${dataDir.path}/conversations.json'),
    channelsFile: File('${dataDir.path}/channels.json'),
  );
  await storage.loadFromCloud();
  final _WsHub wsHub = _WsHub();

  HttpServer server;
  try {
    server = await HttpServer.bind(
      InternetAddress.anyIPv6,
      port,
      v6Only: false,
    );
  } catch (_) {
    server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  }
  stdout.writeln(
    'CalyxChat Auth Server listening on http://127.0.0.1:$port (and http://localhost:$port)',
  );

  await for (final HttpRequest request in server) {
    _setCorsHeaders(request.response);

    if (request.method == 'OPTIONS') {
      request.response.statusCode = HttpStatus.noContent;
      await request.response.close();
      continue;
    }

    try {
      await _handleRequest(request, storage, wsHub);
    } catch (e, st) {
      stderr.writeln('Unhandled error: $e\n$st');
      try {
        await _sendJson(
          request.response,
          HttpStatus.internalServerError,
          <String, dynamic>{'error': 'Internal server error'},
        );
      } catch (_) {}
    }
  }
}

void _setCorsHeaders(HttpResponse response) {
  response.headers
    ..set('Access-Control-Allow-Origin', '*')
    ..set('Access-Control-Allow-Methods', 'GET, POST, PATCH, DELETE, OPTIONS')
    ..set(
      'Access-Control-Allow-Headers',
      'Origin, Content-Type, Accept, Authorization',
    );
}

Future<void> _handleRequest(
  HttpRequest request,
  _AuthStorage storage,
  _WsHub wsHub,
) async {
  final String path = request.uri.path;
  final String method = request.method.toUpperCase();

  if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
    final String? token = request.uri.queryParameters['token'];
    final Map<String, dynamic>? user = token == null
        ? null
        : storage.findUserByToken(token);
    if (user == null) {
      request.response.statusCode = HttpStatus.unauthorized;
      await request.response.close();
      return;
    }
    final String userId = user['id'] as String;
    final WebSocket socket = await WebSocketTransformer.upgrade(request);
    wsHub.register(userId, socket);
    wsHub.broadcastPresence();
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      wsHub.sendToUser(userId, <String, dynamic>{
        'type': 'presence',
        'onlineUserIds': wsHub.onlineUserIds,
      });
    });
    socket.listen(
      (dynamic data) {
        if (data is! String) return;
        try {
          if (wsHub.markActive(userId)) {
            wsHub.broadcastPresence();
          }
          final Map<String, dynamic> event =
              jsonDecode(data) as Map<String, dynamic>;
          if (event['type'] == 'ping') {
            wsHub.sendToUser(userId, <String, dynamic>{'type': 'pong'});
          } else if (event['type'] == 'typing') {
            final String convId = event['conversationId'] as String? ?? '';
            final bool isTyping = event['isTyping'] as bool? ?? false;
            final Map<String, dynamic>? conv = storage.findConversationById(
              convId,
            );
            if (conv != null) {
              final List<String> participants =
                  (conv['participants'] as List<dynamic>).cast<String>();
              if (participants.contains(userId)) {
                for (final String uid in participants) {
                  if (uid != userId) {
                    wsHub.sendToUser(uid, <String, dynamic>{
                      'type': 'typing',
                      'conversationId': convId,
                      'userId': userId,
                      'isTyping': isTyping,
                    });
                  }
                }
              }
            }
          } else if (event['type'] == 'call_offer' ||
              event['type'] == 'call_ringing' ||
              event['type'] == 'call_answer' ||
              event['type'] == 'call_ice' ||
              event['type'] == 'call_end' ||
              event['type'] == 'call_hand_raise' ||
              event['type'] == 'call_reaction' ||
              event['type'] == 'call_blur_state' ||
              event['type'] == 'call_screen_share' ||
              event['type'] == 'lounge_offer' ||
              event['type'] == 'lounge_answer' ||
              event['type'] == 'lounge_ice') {
            final String toUserId = event['toUserId'] as String? ?? '';
            if (toUserId.isNotEmpty) {
              if (event['type'] == 'call_offer' &&
                  !wsHub.onlineUserIds.contains(toUserId)) {
                wsHub.sendToUser(userId, <String, dynamic>{
                  'type': 'call_end',
                  'fromUserId': toUserId,
                  'callId': event['callId'],
                  'reason': 'offline',
                });
              } else {
                final Map<String, dynamic> forwarded =
                    Map<String, dynamic>.from(event)
                      ..['fromUserId'] = userId
                      ..['fromUser'] = _publicUser(user);
                wsHub.sendToUser(toUserId, forwarded);
              }
            }
          } else if (event['type'] == 'call_transfer_request') {
            final int sentCount = wsHub.sendToOtherDevices(
              userId,
              socket,
              <String, dynamic>{
                'type': 'call_transfer_offer',
                'callId': event['callId'],
                'peerId': event['peerId'],
                'peerName': event['peerName'],
                'peerHandle': event['peerHandle'],
                'peerAvatar': event['peerAvatar'],
                'isVideo': event['isVideo'] == true,
                'fromUserId': userId,
              },
            );
            wsHub.sendToSocket(socket, <String, dynamic>{
              'type': 'call_transfer_status',
              'callId': event['callId'],
              'status': sentCount > 0 ? 'sent' : 'no_other_device',
              'deviceCount': sentCount,
            });
          } else if (event['type'] == 'call_transfer_accept') {
            wsHub.sendToOtherDevices(userId, socket, <String, dynamic>{
              'type': 'call_transfer_completed',
              'callId': event['callId'],
            });
          }
        } catch (_) {}
      },
      onDone: () {
        wsHub.unregister(userId, socket);
        wsHub.broadcastPresence();
        if (storage.leaveVoiceLounge(userId)) {
          wsHub.broadcast(<String, dynamic>{
            'type': 'voice_lounge_updated',
            'lounge': storage.getVoiceLounge(),
          });
        }
        if (storage.leaveAllLiveRooms(userId)) {
          wsHub.broadcast(<String, dynamic>{
            'type': 'live_rooms_updated',
            'rooms': storage.getLiveRooms(),
          });
        }
      },
      onError: (_) {
        wsHub.unregister(userId, socket);
        wsHub.broadcastPresence();
        if (storage.leaveVoiceLounge(userId)) {
          wsHub.broadcast(<String, dynamic>{
            'type': 'voice_lounge_updated',
            'lounge': storage.getVoiceLounge(),
          });
        }
        if (storage.leaveAllLiveRooms(userId)) {
          wsHub.broadcast(<String, dynamic>{
            'type': 'live_rooms_updated',
            'rooms': storage.getLiveRooms(),
          });
        }
      },
    );
    return;
  }

  if (method == 'GET' && path == '/api/health') {
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'ok': true,
      'service': 'calyx-auth',
    });
    return;
  }

  if (method == 'POST' && path == '/api/auth/signup') {
    final Map<String, dynamic>? body = await _readJsonBody(request);
    if (body == null) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Invalid JSON body'},
      );
      return;
    }

    final String name = (body['name'] as String? ?? '').trim();
    final String phone = _normalizePhone(body['phone'] as String? ?? '');
    final String email = (body['email'] as String? ?? '').trim().toLowerCase();
    final String password = body['password'] as String? ?? '';
    final bool isLiveSignup = body['isLiveSignup'] == true;
    final String dob = (body['dob'] as String? ?? '').trim();
    final String region = (body['region'] as String? ?? '').trim();
    final String cnic = _normalizeCnic(body['cnic'] as String? ?? '');
    final String mobileOtp = (body['mobileOtp'] as String? ?? '').trim();
    final String emailOtp = (body['emailOtp'] as String? ?? '').trim();
    final String liveUsername = (body['liveUsername'] as String? ?? '').trim();

    if (name.length < 2) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Name must be at least 2 characters'},
      );
      return;
    }
    if (phone.length < 7) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Please enter a valid mobile number'},
      );
      return;
    }
    if (!_isValidEmail(email)) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Please enter a valid email address'},
      );
      return;
    }
    if (password.length < 6) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Password must be at least 6 characters'},
      );
      return;
    }

    if (isLiveSignup) {
      if (dob.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Date of birth is required'},
        );
        return;
      }
      if (region.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Region is required'},
        );
        return;
      }
      if (cnic.length < 13) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Please enter a valid CNIC (at least 13 digits)'},
        );
        return;
      }
      if (mobileOtp.length < 4 || emailOtp.length < 4) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Both Mobile OTP and Email OTP are required'},
        );
        return;
      }
      if (!storage.verifyOtp('live_signup_phone:$phone', mobileOtp)) {
        await _sendJson(
          request.response,
          HttpStatus.unauthorized,
          <String, dynamic>{'error': 'Invalid or expired Mobile OTP'},
        );
        return;
      }
      if (!storage.verifyOtp('live_signup_email:$email', emailOtp)) {
        await _sendJson(
          request.response,
          HttpStatus.unauthorized,
          <String, dynamic>{'error': 'Invalid or expired Email OTP'},
        );
        return;
      }
    }

    if (storage.findUserByPhone(phone) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this mobile number already exists',
      });
      return;
    }
    if (storage.findUserByEmail(email) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this email already exists',
      });
      return;
    }
    if (cnic.isNotEmpty && storage.findUserByCnic(cnic) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this CNIC already exists',
      });
      return;
    }

    final String salt = _randomHex(16);
    final String passwordHash = _hashPassword(password, salt);
    final String handleBase = name.toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]'),
      '',
    );
    final String handle =
        '@${handleBase.isEmpty ? 'calyxuser' : handleBase}.${_randomHex(2)}';

    final Map<String, dynamic> user = <String, dynamic>{
      'id': 'usr_${_randomHex(8)}',
      'name': name,
      'phone': phone,
      'email': email,
      if (dob.isNotEmpty) 'dob': dob,
      if (region.isNotEmpty) 'region': region,
      if (cnic.isNotEmpty) 'cnic': cnic,
      if (isLiveSignup) 'liveDisplayName': name,
      if (isLiveSignup && liveUsername.isNotEmpty) 'liveUsername': liveUsername,
      if (isLiveSignup) 'livePhone': phone,
      if (isLiveSignup) 'liveEmail': email,
      if (isLiveSignup && region.isNotEmpty) 'liveRegion': region,
      if (isLiveSignup) 'liveIdVerified': true,
      if (isLiveSignup) 'liveProfileReady': true,
      if (isLiveSignup) 'isVerified': true,
      'handle': handle,
      'salt': salt,
      'passwordHash': passwordHash,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };

    storage.saveUser(user);
    final String token = storage.createSession(user['id'] as String);

    await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
      'token': token,
      'user': _publicUser(user),
    });
    return;
  }

  if (method == 'POST' && path == '/api/auth/request-live-otp') {
    final Map<String, dynamic>? body = await _readJsonBody(request);
    final String phone = _normalizePhone(body?['phone'] as String? ?? '');
    final String email = (body?['email'] as String? ?? '').trim().toLowerCase();
    final String cnic = _normalizeCnic(body?['cnic'] as String? ?? '');
    if (phone.length < 7) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Please enter a valid mobile number'},
      );
      return;
    }
    if (!_isValidEmail(email)) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Please enter a valid email address'},
      );
      return;
    }
    if (storage.findUserByPhone(phone) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this mobile number already exists',
      });
      return;
    }
    if (storage.findUserByEmail(email) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this email already exists',
      });
      return;
    }
    if (cnic.isNotEmpty && storage.findUserByCnic(cnic) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this CNIC already exists',
      });
      return;
    }

    final String mobileCode = storage.generateOtp('live_signup_phone:$phone');
    final String emailCode = storage.generateOtp('live_signup_email:$email');
    stdout.writeln('[LIVE OTP] phone=$phone -> $mobileCode | email=$email -> $emailCode');
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'ok': true,
      'phone': phone,
      'email': email,
      'expiresInSeconds': 300,
      'demoMobileOtp': mobileCode,
      'demoEmailOtp': emailCode,
    });
    return;
  }

  if (method == 'POST' && path == '/api/auth/login') {
    final Map<String, dynamic>? body = await _readJsonBody(request);
    if (body == null) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Invalid JSON body'},
      );
      return;
    }

    final String rawPhone = (body['phone'] as String? ?? '').trim();
    final String email = (body['email'] as String? ?? '').trim().toLowerCase();
    final String password = body['password'] as String? ?? '';

    final Map<String, dynamic>? user = rawPhone.isNotEmpty
        ? (rawPhone.contains('@')
            ? storage.findUserByEmail(rawPhone.toLowerCase())
            : storage.findUserByPhone(_normalizePhone(rawPhone)))
        : storage.findUserByEmail(email);
    if (user == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Invalid mobile number or password'},
      );
      return;
    }

    final String salt = user['salt'] as String;
    final String expectedHash = user['passwordHash'] as String;
    final String actualHash = _hashPassword(password, salt);

    if (!_constantTimeEquals(expectedHash, actualHash)) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Invalid mobile number or password'},
      );
      return;
    }

    final bool hasTwoStep =
        user['twoStepEnabled'] == true &&
        (user['twoStepPinHash'] as String? ?? '').isNotEmpty;
    if (hasTwoStep) {
      final String twoStepPin = (body['twoStepPin'] as String? ?? '').trim();
      if (twoStepPin.isEmpty) {
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'requiresTwoStep': true,
          'message': 'Enter your 6-digit Two-Step Verification PIN',
        });
        return;
      }
      final String expected2fa = user['twoStepPinHash'] as String;
      final String actual2fa = _hashPassword('2fa:$twoStepPin', salt);
      if (!_constantTimeEquals(expected2fa, actual2fa)) {
        await _sendJson(
          request.response,
          HttpStatus.unauthorized,
          <String, dynamic>{'error': 'Invalid Two-Step Verification PIN'},
        );
        return;
      }
    }

    final String token = storage.createSession(user['id'] as String);
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'token': token,
      'user': _publicUser(user),
    });
    return;
  }

  if (method == 'POST' && path == '/api/auth/request-otp') {
    final Map<String, dynamic>? body = await _readJsonBody(request);
    final String phone = _normalizePhone(body?['phone'] as String? ?? '');
    if (phone.length < 7) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Please enter a valid mobile number'},
      );
      return;
    }

    final String code = storage.generateOtp(phone);
    stdout.writeln('[OTP] $phone -> $code (valid 5 min)');
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'ok': true,
      'phone': phone,
      'expiresInSeconds': 300,
      'demoOtp': code,
    });
    return;
  }

  if (method == 'POST' && path == '/api/auth/verify-otp') {
    final Map<String, dynamic>? body = await _readJsonBody(request);
    final String phone = _normalizePhone(body?['phone'] as String? ?? '');
    final String otp = (body?['otp'] as String? ?? '').trim();
    if (phone.length < 7 || otp.length < 4) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Mobile number and OTP are required'},
      );
      return;
    }

    if (!storage.verifyOtp(phone, otp)) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Invalid or expired OTP code'},
      );
      return;
    }

    final Map<String, dynamic>? user = storage.findUserByPhone(phone);
    if (user == null) {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'ok': true,
        'verified': true,
      });
      return;
    }

    final bool hasTwoStep =
        user['twoStepEnabled'] == true &&
        (user['twoStepPinHash'] as String? ?? '').isNotEmpty;
    if (hasTwoStep) {
      final String twoStepPin = (body?['twoStepPin'] as String? ?? '').trim();
      if (twoStepPin.isEmpty) {
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'requiresTwoStep': true,
          'message': 'Enter your 6-digit Two-Step Verification PIN',
        });
        return;
      }
      final String salt = user['salt'] as String;
      final String expected2fa = user['twoStepPinHash'] as String;
      final String actual2fa = _hashPassword('2fa:$twoStepPin', salt);
      if (!_constantTimeEquals(expected2fa, actual2fa)) {
        await _sendJson(
          request.response,
          HttpStatus.unauthorized,
          <String, dynamic>{'error': 'Invalid Two-Step Verification PIN'},
        );
        return;
      }
    }

    final String token = storage.createSession(user['id'] as String);
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'token': token,
      'user': _publicUser(user),
    });
    return;
  }

  if (method == 'GET' && path == '/api/auth/me') {
    final String? token = _extractBearerToken(request);
    if (token == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Missing auth token'},
      );
      return;
    }

    final Map<String, dynamic>? user = storage.findUserByToken(token);
    if (user == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Session expired or invalid'},
      );
      return;
    }

    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'user': _publicUser(user),
    });
    return;
  }

  if (method == 'PATCH' && path == '/api/auth/me') {
    final String? token = _extractBearerToken(request);
    final Map<String, dynamic>? user = token == null
        ? null
        : storage.findUserByToken(token);
    if (user == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Authentication required.'},
      );
      return;
    }

    final Map<String, dynamic>? body = await _readJsonBody(request);
    final String? rawName = body?['name'] as String?;
    final String? rawHandle = body?['handle'] as String?;
    final String? rawBio = body?['bio'] as String?;
    final String? rawAvatarUrl = body?['avatarUrl'] as String?;

    final String? name = rawName?.trim();
    if (name != null && name.isEmpty) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Name cannot be empty.'},
      );
      return;
    }

    String? normalizedHandle;
    if (rawHandle != null) {
      normalizedHandle = rawHandle.trim();
      if (normalizedHandle.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Handle cannot be empty.'},
        );
        return;
      }
      if (!normalizedHandle.startsWith('@')) {
        normalizedHandle = '@$normalizedHandle';
      }
    }

    final Map<String, dynamic>? updated = storage.updateUserProfile(
      userId: user['id'] as String,
      name: name,
      handle: normalizedHandle,
      bio: rawBio?.trim(),
      avatarUrl: rawAvatarUrl?.trim(),
    );
    if (updated == null) {
      await _sendJson(request.response, HttpStatus.notFound, <String, dynamic>{
        'error': 'User not found.',
      });
      return;
    }

    final Map<String, dynamic> publicUser = _publicUser(updated);
    wsHub.broadcast(<String, dynamic>{
      'type': 'user_updated',
      'user': publicUser,
    });

    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'user': publicUser,
    });
    return;
  }

  if (method == 'DELETE' && path == '/api/auth/me') {
    final String? token = _extractBearerToken(request);
    final Map<String, dynamic>? user = token == null
        ? null
        : storage.findUserByToken(token);
    if (user == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Authentication required.'},
      );
      return;
    }
    storage.deleteUser(user['id'] as String);
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'ok': true,
      'deleted': true,
    });
    return;
  }

  if (method == 'POST' && path == '/api/auth/2fa') {
    final String? token = _extractBearerToken(request);
    final Map<String, dynamic>? user = token == null
        ? null
        : storage.findUserByToken(token);
    if (user == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Authentication required.'},
      );
      return;
    }

    final Map<String, dynamic>? body = await _readJsonBody(request);
    final bool enabled = body?['enabled'] == true;
    final String salt = user['salt'] as String;

    if (enabled) {
      final String pin = (body?['pin'] as String? ?? '').trim();
      if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Two-Step PIN must be 6 digits.'},
        );
        return;
      }
      final String pinHash = _hashPassword('2fa:$pin', salt);
      final Map<String, dynamic>? updated = storage.updateTwoStepPin(
        userId: user['id'] as String,
        enabled: true,
        pinHash: pinHash,
      );
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': _publicUser(updated ?? user),
      });
      return;
    } else {
      final bool wasEnabled =
          user['twoStepEnabled'] == true &&
          (user['twoStepPinHash'] as String? ?? '').isNotEmpty;
      if (wasEnabled) {
        final String currentPin = (body?['currentPin'] as String? ?? '').trim();
        final String expected2fa = user['twoStepPinHash'] as String;
        final String actual2fa = _hashPassword('2fa:$currentPin', salt);
        if (currentPin.isEmpty ||
            !_constantTimeEquals(expected2fa, actual2fa)) {
          await _sendJson(
            request.response,
            HttpStatus.unauthorized,
            <String, dynamic>{'error': 'Invalid current 2FA PIN.'},
          );
          return;
        }
      }
      final Map<String, dynamic>? updated = storage.updateTwoStepPin(
        userId: user['id'] as String,
        enabled: false,
        pinHash: '',
      );
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': _publicUser(updated ?? user),
      });
      return;
    }
  }

  if (method == 'POST' && path == '/api/auth/logout') {
    final String? token = _extractBearerToken(request);
    if (token != null) {
      storage.deleteSession(token);
    }
    await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
      'ok': true,
    });
    return;
  }

  if (method == 'GET' && path.startsWith('/api/uploads/')) {
    final String fileName = Uri.decodeComponent(
      path.substring('/api/uploads/'.length),
    );
    if (fileName.isEmpty ||
        fileName.contains('..') ||
        fileName.contains('/') ||
        fileName.contains('\\')) {
      await _sendJson(
        request.response,
        HttpStatus.badRequest,
        <String, dynamic>{'error': 'Invalid file name'},
      );
      return;
    }
    final File uploadFile = File('server/data/uploads/$fileName');
    if (!uploadFile.existsSync()) {
      await _restoreUploadFromFirestore(fileName, uploadFile);
    }
    if (!uploadFile.existsSync()) {
      await _sendJson(request.response, HttpStatus.notFound, <String, dynamic>{
        'error': 'File not found',
      });
      return;
    }
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = _contentTypeFor(fileName);
    request.response.headers.set('Cache-Control', 'public, max-age=31536000');
    final bool isDownload = request.uri.queryParameters['download'] == '1';
    if (isDownload) {
      final String requestedName = (request.uri.queryParameters['name'] ?? '')
          .trim();
      final String fallbackName = fileName.contains('_')
          ? fileName.substring(fileName.indexOf('_') + 1)
          : fileName;
      final String downloadName =
          (requestedName.isNotEmpty ? requestedName : fallbackName)
              .replaceAll('"', '_')
              .replaceAll('\r', '')
              .replaceAll('\n', '');
      request.response.headers.set(
        'Content-Disposition',
        'attachment; filename="$downloadName"',
      );
    } else {
      request.response.headers.set('Content-Disposition', 'inline');
    }
    await request.response.addStream(uploadFile.openRead());
    await request.response.close();
    return;
  }

  // --- Authenticated User, Chat & Channel Endpoints ---
  if (path.startsWith('/api/users') ||
      path.startsWith('/api/chats') ||
      path.startsWith('/api/groups') ||
      path.startsWith('/api/channels') ||
      path.startsWith('/api/voice-lounge') ||
      path.startsWith('/api/live') ||
      path.startsWith('/api/wallet') ||
      path.startsWith('/api/verified') ||
      path.startsWith('/api/uploads') ||
      path == '/api/webrtc/ice-servers') {
    final String? token = _extractBearerToken(request);
    final Map<String, dynamic>? me = token == null
        ? null
        : storage.findUserByToken(token);
    if (me == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Authentication required'},
      );
      return;
    }
    final String myId = me['id'] as String;
    if (wsHub.markActive(myId)) {
      wsHub.broadcastPresence();
    }

    if (method == 'GET' && path == '/api/voice-lounge') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounge': storage.getVoiceLounge(),
      });
      return;
    }

    if (method == 'POST' && path == '/api/voice-lounge/join') {
      final Map<String, dynamic> lounge = storage.joinVoiceLounge(myId);
      wsHub.broadcast(<String, dynamic>{
        'type': 'voice_lounge_updated',
        'lounge': lounge,
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounge': lounge,
      });
      return;
    }

    if (method == 'POST' && path == '/api/voice-lounge/leave') {
      storage.leaveVoiceLounge(myId);
      final Map<String, dynamic> lounge = storage.getVoiceLounge();
      wsHub.broadcast(<String, dynamic>{
        'type': 'voice_lounge_updated',
        'lounge': lounge,
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounge': lounge,
      });
      return;
    }

    if (method == 'PATCH' && path == '/api/voice-lounge') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String title = (body?['title'] as String? ?? '').trim();
      if (title.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Lounge title cannot be empty'},
        );
        return;
      }
      final Map<String, dynamic> lounge = storage.renameVoiceLounge(title);
      wsHub.broadcast(<String, dynamic>{
        'type': 'voice_lounge_updated',
        'lounge': lounge,
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounge': lounge,
      });
      return;
    }

    if (method == 'POST' && path == '/api/voice-lounge/action') {
      final Map<String, dynamic> body =
          await _readJsonBody(request) ?? <String, dynamic>{};
      final Map<String, dynamic> lounge = storage.applyVoiceLoungeAction(
        myId,
        body,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'voice_lounge_updated',
        'lounge': lounge,
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounge': lounge,
      });
      return;
    }

    if (method == 'GET' && path == '/api/voice-lounges') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounges': storage.getVoiceLounges(),
      });
      return;
    }

    if (method == 'POST' && path == '/api/voice-lounges') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String title = (body?['title'] as String? ?? '').trim();
      final String category =
          (body?['category'] as String? ?? 'Trending').trim();
      final String notice = (body?['notice'] as String? ?? '').trim();
      if (title.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Room title cannot be empty'},
        );
        return;
      }
      final Map<String, dynamic> created = storage.createVoiceLoungeRoom(
        creatorId: myId,
        title: title,
        category: category,
        notice: notice,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'voice_lounges_updated',
        'lounges': storage.getVoiceLounges(),
      });
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'lounge': created,
        'lounges': storage.getVoiceLounges(),
      });
      return;
    }

    final RegExp vlRoomRoute = RegExp(r'^/api/voice-lounges/([^/]+)$');
    final RegExpMatch? vlRoomMatch = vlRoomRoute.firstMatch(path);
    if (vlRoomMatch != null) {
      final String roomId = Uri.decodeComponent(vlRoomMatch.group(1)!);
      if (method == 'PATCH') {
        final Map<String, dynamic>? body = await _readJsonBody(request);
        final Map<String, dynamic>? updated = storage.updateVoiceLoungeRoom(
          roomId: roomId,
          title: body?['title'] as String?,
          category: body?['category'] as String?,
          notice: body?['notice'] as String?,
        );
        if (updated == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'voice_lounges_updated',
          'lounges': storage.getVoiceLounges(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'lounge': updated,
        });
        return;
      }
      if (method == 'DELETE') {
        final bool removed = storage.deleteVoiceLoungeRoom(roomId);
        if (!removed) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'voice_lounges_updated',
          'lounges': storage.getVoiceLounges(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'ok': true,
          'lounges': storage.getVoiceLounges(),
        });
        return;
      }
    }

    final RegExp vlSubRoute =
        RegExp(r'^/api/voice-lounges/([^/]+)/(join|leave|action)$');
    final RegExpMatch? vlSubMatch = vlSubRoute.firstMatch(path);
    if (method == 'POST' && vlSubMatch != null) {
      final String roomId = Uri.decodeComponent(vlSubMatch.group(1)!);
      final String op = vlSubMatch.group(2)!;
      final Map<String, dynamic> body =
          op == 'action'
              ? (await _readJsonBody(request) ?? <String, dynamic>{})
              : <String, dynamic>{};
      final Map<String, dynamic>? updated = storage.operateVoiceLoungeRoom(
        roomId: roomId,
        userId: myId,
        op: op,
        body: body,
      );
      if (updated == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Room not found'},
        );
        return;
      }
      wsHub.broadcast(<String, dynamic>{
        'type': 'voice_lounges_updated',
        'lounges': storage.getVoiceLounges(),
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'lounge': updated,
      });
      return;
    }

    if (method == 'GET' && path == '/api/groups') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'groups': storage.getGroupsForUser(myId),
      });
      return;
    }

    if (method == 'POST' && path == '/api/groups') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String name = (body?['name'] as String? ?? '').trim();
      final String description = (body?['description'] as String? ?? '').trim();
      final bool isPublic = body?['isPublic'] == true;
      final List<String> memberIds =
          (body?['memberIds'] as List<dynamic>? ?? <dynamic>[])
              .map((dynamic e) => e.toString())
              .toList();
      if (name.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Group name cannot be empty'},
        );
        return;
      }
      final Map<String, dynamic> grp = storage.createGroup(
        creatorId: myId,
        name: name,
        description: description,
        isPublic: isPublic,
        memberIds: memberIds,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'groups_updated',
        'groups': storage.getAllPublicGroups(),
      });
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'group': grp,
      });
      return;
    }

    final RegExp grpRoute = RegExp(r'^/api/groups/([^/]+)$');
    final RegExpMatch? grpMatch = grpRoute.firstMatch(path);
    if (grpMatch != null) {
      final String groupId = Uri.decodeComponent(grpMatch.group(1)!);
      if (method == 'PATCH') {
        final Map<String, dynamic>? body = await _readJsonBody(request);
        final Map<String, dynamic>? updated = storage.updateGroup(
          groupId: groupId,
          name: body?['name'] as String?,
          description: body?['description'] as String?,
          isPublic: body?['isPublic'] as bool?,
        );
        if (updated == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Group not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'groups_updated',
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'group': updated,
        });
        return;
      }
      if (method == 'DELETE') {
        final bool removed = storage.deleteGroup(groupId);
        if (!removed) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Group not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'groups_updated',
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'ok': true,
        });
        return;
      }
    }

    final RegExp grpOpRoute = RegExp(r'^/api/groups/([^/]+)/(join|leave)$');
    final RegExpMatch? grpOpMatch = grpOpRoute.firstMatch(path);
    if (method == 'POST' && grpOpMatch != null) {
      final String groupId = Uri.decodeComponent(grpOpMatch.group(1)!);
      final String op = grpOpMatch.group(2)!;
      final Map<String, dynamic>? grp = op == 'join'
          ? storage.joinPublicGroup(groupId, myId)
          : storage.leaveGroup(groupId, myId);
      if (grp == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Group not found'},
        );
        return;
      }
      wsHub.broadcast(<String, dynamic>{
        'type': 'groups_updated',
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'group': grp,
      });
      return;
    }

    if (method == 'GET' && path == '/api/live/rooms') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'rooms': storage.getLiveRooms(),
      });
      return;
    }

    if (method == 'POST' && path == '/api/live/rooms') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String title = (body?['title'] as String? ?? '').trim();
      final String mode = (body?['mode'] as String? ?? 'voice') == 'video'
          ? 'video'
          : 'voice';
      final String layout = (body?['layout'] as String? ?? 'nine_seat').trim();
      final Map<String, dynamic> room = storage.createLiveRoom(
        hostId: myId,
        title: title.isEmpty ? '${me['name']} Live' : title,
        mode: mode,
        layout: layout,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'live_rooms_updated',
        'rooms': storage.getLiveRooms(),
      });
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'room': room,
        'rooms': storage.getLiveRooms(),
      });
      return;
    }

    final RegExp liveActionRe = RegExp(
      r'^/api/live/rooms/([^/]+)/(join|leave|seat|hand|mode|chat|gift|reaction|like)$',
    );
    final Match? liveMatch = liveActionRe.firstMatch(path);
    if (liveMatch != null) {
      final String roomId = Uri.decodeComponent(liveMatch.group(1)!);
      final String action = liveMatch.group(2)!;
      final Map<String, dynamic>? body = method == 'GET'
          ? null
          : await _readJsonBody(request);

      if (action == 'join' && method == 'POST') {
        if (storage.isBlockedFromLiveRoom(roomId, myId)) {
          await _sendJson(
            request.response,
            HttpStatus.forbidden,
            <String, dynamic>{
              'error': 'You have been blocked from this live room by the host',
            },
          );
          return;
        }
        final bool asSpeaker = body?['asSpeaker'] == true;
        final Map<String, dynamic>? room = storage.joinLiveRoom(
          roomId,
          myId,
          asSpeaker: asSpeaker,
        );
        if (room == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Live room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'room': room,
        });
        return;
      }

      if (action == 'leave' && method == 'POST') {
        storage.leaveLiveRoom(roomId, myId);
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'rooms': storage.getLiveRooms(),
        });
        return;
      }

      if (action == 'seat' && method == 'POST') {
        final int seatIndex = (body?['seatIndex'] as num?)?.toInt() ?? -1;
        final String seatAction = (body?['action'] as String? ?? 'take').trim();
        final String? targetUserId = body?['targetUserId'] as String?;
        if (seatAction == 'request_camera' && targetUserId != null) {
          final Map<String, dynamic>? room = storage.getLiveRoomIfHost(
            roomId,
            myId,
          );
          if (room == null) {
            await _sendJson(
              request.response,
              HttpStatus.forbidden,
              <String, dynamic>{'error': 'Only host can request guest camera'},
            );
            return;
          }
          wsHub.broadcast(<String, dynamic>{
            'type': 'live_room_camera_request',
            'roomId': roomId,
            'targetUserId': targetUserId,
            'hostName': me['name'] ?? 'Host',
          });
          await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
            'room': room,
          });
          return;
        }
        final Map<String, dynamic>? room = storage.updateLiveRoomSeat(
          roomId: roomId,
          actorId: myId,
          seatIndex: seatIndex,
          action: seatAction,
          targetUserId: targetUserId,
        );
        if (room == null) {
          await _sendJson(
            request.response,
            HttpStatus.badRequest,
            <String, dynamic>{'error': 'Unable to update seat'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'room': room,
        });
        return;
      }

      if (action == 'hand' && method == 'POST') {
        final String handAction = (body?['action'] as String? ?? 'raise')
            .trim();
        final String? targetUserId = body?['targetUserId'] as String?;
        final Map<String, dynamic>? room = storage.updateLiveRoomHand(
          roomId: roomId,
          actorId: myId,
          action: handAction,
          targetUserId: targetUserId,
        );
        if (room == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Live room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'room': room,
        });
        return;
      }

      if (action == 'mode' && method == 'PATCH') {
        final Map<String, dynamic>? room = storage.updateLiveRoomMode(
          roomId: roomId,
          actorId: myId,
          title: body?['title'] as String?,
          mode: body?['mode'] as String?,
          layout: body?['layout'] as String?,
          bigScreenUserId: body?['bigScreenUserId'] as String?,
          pkActive: body?['pkActive'] as bool?,
          pkRightName: body?['pkRightName'] as String?,
          pkReset: body?['pkReset'] == true,
          goals: body?['goals'] as List<dynamic>?,
        );
        if (room == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Live room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'room': room,
        });
        return;
      }

      if (action == 'chat' && method == 'POST') {
        final String text = (body?['text'] as String? ?? '').trim();
        if (text.isEmpty) {
          await _sendJson(
            request.response,
            HttpStatus.badRequest,
            <String, dynamic>{'error': 'Message text required'},
          );
          return;
        }
        final Map<String, dynamic>? msg = storage.addLiveRoomMessage(
          roomId: roomId,
          userId: myId,
          text: text,
        );
        if (msg == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Live room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_room_chat',
          'roomId': roomId,
          'message': msg,
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'message': msg,
        });
        return;
      }

      if (action == 'gift' && method == 'POST') {
        final String giftName = (body?['giftName'] as String? ?? 'Calyx Lotus')
            .trim();
        final String emoji = (body?['emoji'] as String? ?? '🪷').trim();
        final int points = (body?['points'] as num?)?.toInt() ?? 10;
        final String side = (body?['side'] as String? ?? 'left') == 'right'
            ? 'right'
            : 'left';
        final String? recipientId = (body?['recipientId'] as String?)?.trim();
        final String? recipientName = (body?['recipientName'] as String?)
            ?.trim();
        final Map<String, dynamic>? result = storage.sendLiveRoomGift(
          roomId: roomId,
          senderId: myId,
          giftName: giftName,
          emoji: emoji,
          points: points,
          side: side,
          recipientId: recipientId,
          recipientName: recipientName,
        );
        if (result == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Live room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_room_gift',
          'roomId': roomId,
          'gift': result['gift'],
        });
        if (result['user'] is Map<String, dynamic>) {
          wsHub.broadcast(<String, dynamic>{
            'type': 'user_updated',
            'user': result['user'],
          });
        }
        if (result['hostUser'] is Map<String, dynamic>) {
          wsHub.broadcast(<String, dynamic>{
            'type': 'user_updated',
            'user': result['hostUser'],
          });
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, result);
        return;
      }

      if (action == 'reaction' && method == 'POST') {
        final String emoji = (body?['emoji'] as String? ?? '👏').trim();
        final String label = (body?['label'] as String? ?? 'Applause').trim();
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_room_reaction',
          'roomId': roomId,
          'senderName': me['name'],
          'emoji': emoji,
          'label': label,
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'ok': true,
        });
        return;
      }

      if (action == 'like' && method == 'POST') {
        final Map<String, dynamic>? room = storage.likeLiveRoom(roomId);
        if (room == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Live room not found'},
          );
          return;
        }
        wsHub.broadcast(<String, dynamic>{
          'type': 'live_rooms_updated',
          'rooms': storage.getLiveRooms(),
        });
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'room': room,
        });
        return;
      }
    }

    if (method == 'POST' && path == '/api/live/profile/send-otp') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String phone = _normalizePhone(body?['phone'] as String? ?? '');
      final String email = (body?['email'] as String? ?? '').trim();
      if (phone.length < 7 || email.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{
            'error': 'Valid Gmail and phone number are required',
          },
        );
        return;
      }
      final String code = storage.generateOtp('live:$phone');
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'ok': true,
        'devOtp': code,
      });
      return;
    }

    if (method == 'POST' && path == '/api/live/profile/verify-otp') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String phone = _normalizePhone(body?['phone'] as String? ?? '');
      final String email = (body?['email'] as String? ?? '').trim();
      final String region = (body?['region'] as String? ?? 'Qatar').trim();
      final String otp = (body?['otp'] as String? ?? '').trim();
      if (!storage.verifyOtp('live:$phone', otp)) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Invalid or expired OTP'},
        );
        return;
      }
      final Map<String, dynamic>? updated = storage.verifyLiveProfileOtp(
        myId,
        email: email,
        phone: phone,
        region: region,
      );
      if (updated == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'User not found'},
        );
        return;
      }
      final Map<String, dynamic> pub = _publicUser(updated);
      wsHub.broadcast(<String, dynamic>{'type': 'user_updated', 'user': pub});
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': pub,
      });
      return;
    }

    if (method == 'PATCH' && path == '/api/live/profile') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final Map<String, dynamic>? updated = storage.updateLiveProfile(
        myId,
        name: body?['name'] as String?,
        liveUsername: body?['liveUsername'] as String?,
        email: body?['email'] as String?,
        phone: body?['phone'] as String?,
        region: body?['region'] as String?,
        bio: body?['bio'] as String?,
        avatarUrl: body?['avatarUrl'] as String?,
        password: body?['password'] as String?,
      );
      if (updated == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'User not found'},
        );
        return;
      }
      final Map<String, dynamic> pub = _publicUser(updated);
      wsHub.broadcast(<String, dynamic>{'type': 'user_updated', 'user': pub});
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': pub,
      });
      return;
    }

    if (method == 'GET' && path == '/api/live/videos') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'videos': storage.getLiveVideos(myId),
      });
      return;
    }

    if (method == 'POST' && path == '/api/live/videos') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String title = (body?['title'] as String? ?? '').trim();
      final String videoUrl = (body?['videoUrl'] as String? ?? '').trim();
      if (videoUrl.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'videoUrl is required'},
        );
        return;
      }
      final Map<String, dynamic> video = storage.createLiveVideo(
        userId: myId,
        title: title.isEmpty ? 'Calyx Short' : title,
        videoUrl: videoUrl,
      );
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'video': video,
      });
      return;
    }

    final RegExp liveVideoActionRe = RegExp(
      r'^/api/live/videos/([^/]+)/(like|view)$',
    );
    final Match? liveVideoMatch = liveVideoActionRe.firstMatch(path);
    if (liveVideoMatch != null && method == 'POST') {
      final String videoId = Uri.decodeComponent(liveVideoMatch.group(1)!);
      final String action = liveVideoMatch.group(2)!;
      final Map<String, dynamic>? video = action == 'like'
          ? storage.toggleLiveVideoLike(videoId, myId)
          : storage.recordLiveVideoView(videoId, myId);
      if (video == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Video not found'},
        );
        return;
      }
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'video': video,
      });
      return;
    }

    if (method == 'POST' && path == '/api/wallet/topup') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final int amount = (body?['amount'] as num?)?.toInt() ?? 0;
      final String targetUserId = (body?['targetUserId'] as String? ?? myId)
          .trim();
      if (amount <= 0 || amount > 100000) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Invalid top-up amount'},
        );
        return;
      }
      final Map<String, dynamic>? updated = storage.topUpUserCoins(
        targetUserId,
        amount,
      );
      if (updated == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'User not found'},
        );
        return;
      }
      final Map<String, dynamic> pub = _publicUser(updated);
      wsHub.broadcast(<String, dynamic>{'type': 'user_updated', 'user': pub});
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': pub,
      });
      return;
    }

    if (method == 'POST' && path == '/api/wallet/reset-level') {
      final Map<String, dynamic>? updated = storage.resetUserLevel(myId);
      if (updated == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'User not found'},
        );
        return;
      }
      final Map<String, dynamic> pub = _publicUser(updated);
      wsHub.broadcast(<String, dynamic>{'type': 'user_updated', 'user': pub});
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': pub,
      });
      return;
    }

    if (method == 'POST' && path == '/api/wallet/recharge-request') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final int coins = (body?['coins'] as num?)?.toInt() ?? 0;
      final int bonus = (body?['bonus'] as num?)?.toInt() ?? 0;
      final String currency = (body?['currency'] as String? ?? 'USD').trim();
      final String localPrice = (body?['localPrice'] as String? ?? '\$0.00')
          .trim();
      final String paymentMethod = (body?['paymentMethod'] as String? ?? 'Card')
          .trim();
      final String reference = (body?['reference'] as String? ?? '').trim();
      if (coins <= 0 || coins > 500000 || reference.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{
            'error': 'Valid coin pack and payment reference are required',
          },
        );
        return;
      }
      final Map<String, dynamic> reqItem = storage.createWalletRechargeRequest(
        userId: myId,
        userName: (me['name'] as String? ?? 'User'),
        userHandle: (me['handle'] as String? ?? ''),
        coins: coins,
        bonus: bonus,
        currency: currency,
        localPrice: localPrice,
        paymentMethod: paymentMethod,
        reference: reference,
      );
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'request': reqItem,
      });
      return;
    }

    if (method == 'GET' && path == '/api/wallet/requests') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'requests': storage.getWalletRequestsFor(
          myId,
          isAdmin: _isAdminUser(me),
        ),
      });
      return;
    }

    final RegExp walletReqActionRe = RegExp(
      r'^/api/wallet/requests/([^/]+)/(approve|reject)$',
    );
    final Match? walletReqMatch = walletReqActionRe.firstMatch(path);
    if (walletReqMatch != null && method == 'POST') {
      if (!_isAdminUser(me)) {
        await _sendJson(
          request.response,
          HttpStatus.forbidden,
          <String, dynamic>{'error': 'Admin access required'},
        );
        return;
      }
      final String reqId = Uri.decodeComponent(walletReqMatch.group(1)!);
      final String action = walletReqMatch.group(2)!;
      if (action == 'approve') {
        final Map<String, dynamic>? result = storage
            .approveWalletRechargeRequest(reqId);
        if (result == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Pending request not found'},
          );
          return;
        }
        final Map<String, dynamic> pub = _publicUser(
          result['user'] as Map<String, dynamic>,
        );
        wsHub.broadcast(<String, dynamic>{'type': 'user_updated', 'user': pub});
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'request': result['request'],
          'user': pub,
        });
        return;
      } else {
        final Map<String, dynamic>? updated = storage
            .rejectWalletRechargeRequest(reqId);
        if (updated == null) {
          await _sendJson(
            request.response,
            HttpStatus.notFound,
            <String, dynamic>{'error': 'Pending request not found'},
          );
          return;
        }
        await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
          'request': updated,
        });
        return;
      }
    }

    if (method == 'POST' && path == '/api/verified/apply') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String tier = (body?['tier'] as String? ?? 'creator').trim();
      final Map<String, dynamic>? updated = storage.applyVerifiedBadge(
        myId,
        tier: tier,
      );
      if (updated == null) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Unable to verify account'},
        );
        return;
      }
      final Map<String, dynamic> pub = _publicUser(updated);
      wsHub.broadcast(<String, dynamic>{'type': 'user_updated', 'user': pub});
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'user': pub,
      });
      return;
    }

    if (method == 'GET' && path == '/api/webrtc/ice-servers') {
      final List<Map<String, dynamic>> iceServers = <Map<String, dynamic>>[
        <String, dynamic>{
          'urls': <String>[
            'stun:stun.l.google.com:19302',
            'stun:stun1.l.google.com:19302',
            'stun:stun2.l.google.com:19302',
            'stun:stun.cloudflare.com:3478',
          ],
        },
      ];
      final String turnUrl = (Platform.environment['TURN_URL'] ?? '').trim();
      final String turnUser = (Platform.environment['TURN_USERNAME'] ?? '')
          .trim();
      final String turnCred = (Platform.environment['TURN_CREDENTIAL'] ?? '')
          .trim();
      if (turnUrl.isNotEmpty) {
        iceServers.add(<String, dynamic>{
          'urls': turnUrl,
          if (turnUser.isNotEmpty) 'username': turnUser,
          if (turnCred.isNotEmpty) 'credential': turnCred,
        });
      }
      final File turnFile = File('server/data/turn.json');
      if (turnFile.existsSync()) {
        try {
          final dynamic decoded = jsonDecode(turnFile.readAsStringSync());
          if (decoded is List) {
            for (final dynamic item in decoded) {
              if (item is Map<String, dynamic>) {
                iceServers.add(item);
              }
            }
          }
        } catch (_) {}
      }
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'iceServers': iceServers,
      });
      return;
    }

    if (method == 'GET' && path == '/api/channels') {
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'channels': storage.getChannels(),
      });
      return;
    }

    if (method == 'POST' && path == '/api/channels') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String rawSlug = (body?['slug'] as String? ?? '').trim();
      final String slug = rawSlug
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\-_\s]'), '')
          .replaceAll(RegExp(r'\s+'), '-');
      final String subtitle = (body?['subtitle'] as String? ?? '').trim();

      if (slug.length < 2) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{
            'error': 'Channel name must be at least 2 characters',
          },
        );
        return;
      }

      if (storage.findChannelBySlug(slug) != null) {
        await _sendJson(
          request.response,
          HttpStatus.conflict,
          <String, dynamic>{'error': 'Channel #$slug already exists'},
        );
        return;
      }

      final Map<String, dynamic> channel = storage.createChannel(
        slug: slug,
        subtitle: subtitle.isEmpty ? 'Community Space' : subtitle,
        creatorName: me['name'] as String,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'channel_created',
        'channel': channel,
      });
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'channel': channel,
      });
      return;
    }

    final RegExp chRenameRoute = RegExp(r'^/api/channels/([^/]+)$');
    final RegExpMatch? renameMatch = chRenameRoute.firstMatch(path);
    if (method == 'PATCH' && renameMatch != null) {
      final String channelId = Uri.decodeComponent(renameMatch.group(1)!);
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String rawSlug = (body?['slug'] as String? ?? '').trim();
      final String slug = rawSlug
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\-_\s]'), '')
          .replaceAll(RegExp(r'\s+'), '-');
      final String subtitle = (body?['subtitle'] as String? ?? '').trim();

      if (slug.length < 2) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{
            'error': 'Channel name must be at least 2 characters',
          },
        );
        return;
      }

      final Map<String, dynamic>? existing = storage.findChannelById(channelId);
      if (existing == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Channel not found'},
        );
        return;
      }

      final Map<String, dynamic>? conflict = storage.findChannelBySlug(slug);
      if (conflict != null && conflict['id'] != channelId) {
        await _sendJson(
          request.response,
          HttpStatus.conflict,
          <String, dynamic>{'error': 'Channel #$slug already exists'},
        );
        return;
      }

      final Map<String, dynamic> updated = storage.renameChannel(
        channelId: channelId,
        slug: slug,
        subtitle: subtitle,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'channel_updated',
        'channel': updated,
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'channel': updated,
      });
      return;
    }

    if (method == 'DELETE' && renameMatch != null) {
      final String channelId = Uri.decodeComponent(renameMatch.group(1)!);
      final bool removed = storage.deleteChannel(channelId);
      if (!removed) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Channel not found'},
        );
        return;
      }
      wsHub.broadcast(<String, dynamic>{
        'type': 'channel_deleted',
        'channelId': channelId,
      });
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'ok': true,
        'channelId': channelId,
      });
      return;
    }

    final RegExp chMsgRoute = RegExp(r'^/api/channels/([^/]+)/messages$');
    final RegExpMatch? chMatch = chMsgRoute.firstMatch(path);
    if (method == 'POST' && chMatch != null) {
      final String channelId = Uri.decodeComponent(chMatch.group(1)!);
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String text = (body?['text'] as String? ?? '').trim();
      if (text.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Message text cannot be empty'},
        );
        return;
      }

      final Map<String, dynamic>? ch = storage.findChannelById(channelId);
      if (ch == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Channel not found'},
        );
        return;
      }

      final Map<String, dynamic> msg = storage.appendChannelMessage(
        channelId: channelId,
        senderId: myId,
        senderName: me['name'] as String,
        text: text,
      );
      wsHub.broadcast(<String, dynamic>{
        'type': 'channel_message',
        'channelId': channelId,
        'channel': ch,
        'message': msg,
      });
      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'message': msg,
        'channel': ch,
      });
      return;
    }

    if (method == 'GET' && path == '/api/users') {
      final String q = (request.uri.queryParameters['q'] ?? '')
          .trim()
          .toLowerCase();
      final List<Map<String, dynamic>> users = storage
          .searchUsers(q, excludeUserId: myId)
          .map(_publicUser)
          .toList();
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'users': users,
        'onlineUserIds': wsHub.onlineUserIds,
      });
      return;
    }

    if (method == 'GET' && path == '/api/chats') {
      final List<Map<String, dynamic>> convs = storage.getConversationsForUser(
        myId,
      );
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'conversations': convs,
        'onlineUserIds': wsHub.onlineUserIds,
      });
      return;
    }

    if (method == 'POST' && path == '/api/chats/start') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String peerId = (body?['peerId'] as String? ?? '').trim();
      final Map<String, dynamic>? peer = storage.findUserById(peerId);
      if (peer == null || peerId == myId) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Valid peer user not found'},
        );
        return;
      }
      final Map<String, dynamic> conv = storage.getOrCreateDm(myId, peerId);
      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'conversation': storage.formatConversationForUser(conv, myId),
      });
      return;
    }

    if (method == 'POST' && path == '/api/uploads') {
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String rawName = (body?['fileName'] as String? ?? 'file.bin')
          .trim();
      final String mimeType =
          (body?['mimeType'] as String? ?? 'application/octet-stream').trim();
      final String dataBase64 = body?['dataBase64'] as String? ?? '';
      if (dataBase64.isEmpty) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'File data is empty'},
        );
        return;
      }

      final List<int> bytes;
      try {
        bytes = base64Decode(dataBase64);
      } catch (_) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Invalid base64 file data'},
        );
        return;
      }

      final Directory uploadDir = Directory('server/data/uploads');
      if (!uploadDir.existsSync()) {
        uploadDir.createSync(recursive: true);
      }
      final String safeName = rawName.replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]'),
        '_',
      );
      final String storedName = '${_randomHex(6)}_$safeName';
      final File outFile = File('${uploadDir.path}/$storedName');
      outFile.writeAsBytesSync(bytes);
      _persistUploadToFirestore(storedName, mimeType, dataBase64);

      final String lower = rawName.toLowerCase();
      final String kind;
      if (mimeType.startsWith('image/') ||
          lower.endsWith('.png') ||
          lower.endsWith('.jpg') ||
          lower.endsWith('.jpeg') ||
          lower.endsWith('.gif') ||
          lower.endsWith('.webp')) {
        kind = 'image';
      } else if (mimeType.startsWith('video/') ||
          lower.endsWith('.mp4') ||
          lower.endsWith('.mov') ||
          lower.endsWith('.webm') ||
          lower.endsWith('.mkv') ||
          lower.endsWith('.avi')) {
        kind = 'video';
      } else {
        kind = 'file';
      }

      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'url': '/api/uploads/${Uri.encodeComponent(storedName)}',
        'fileName': rawName,
        'fileSize': _formatFileSize(bytes.length),
        'mimeType': mimeType,
        'kind': kind,
      });
      return;
    }

    final RegExp msgRoute = RegExp(r'^/api/chats/([^/]+)/messages$');
    final RegExpMatch? match = msgRoute.firstMatch(path);
    if (method == 'POST' && match != null) {
      final String convId = Uri.decodeComponent(match.group(1)!);
      final Map<String, dynamic>? body = await _readJsonBody(request);
      final String text = (body?['text'] as String? ?? '').trim();
      final String type = (body?['type'] as String? ?? 'text').trim();
      final String? fileName = body?['fileName'] as String?;
      final String? fileSize = body?['fileSize'] as String?;
      final String? fileUrl = body?['fileUrl'] as String?;
      final String? mimeType = body?['mimeType'] as String?;
      final String? voiceDuration = body?['voiceDuration'] as String?;
      final bool isViewOnce = body?['isViewOnce'] == true;
      final Map<String, dynamic>? meta = body?['meta'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(body!['meta'] as Map<String, dynamic>)
          : null;

      if (text.isEmpty && fileUrl == null && meta == null) {
        await _sendJson(
          request.response,
          HttpStatus.badRequest,
          <String, dynamic>{'error': 'Message text cannot be empty'},
        );
        return;
      }

      final Map<String, dynamic>? conv = storage.findConversationById(convId);
      if (conv == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Conversation not found'},
        );
        return;
      }

      final List<String> participants = (conv['participants'] as List<dynamic>)
          .cast<String>();
      if (!participants.contains(myId)) {
        await _sendJson(
          request.response,
          HttpStatus.forbidden,
          <String, dynamic>{'error': 'Not a participant in this chat'},
        );
        return;
      }

      final Map<String, dynamic> msg = storage.appendMessage(
        convId: convId,
        senderId: myId,
        senderName: me['name'] as String,
        text: text,
        type: type,
        fileName: fileName,
        fileSize: fileSize,
        fileUrl: fileUrl,
        mimeType: mimeType,
        voiceDuration: voiceDuration,
        isViewOnce: isViewOnce,
        meta: meta,
      );

      for (final String uid in participants) {
        wsHub.sendToUser(uid, <String, dynamic>{
          'type': 'new_message',
          'conversationId': convId,
          'conversation': storage.formatConversationForUser(conv, uid),
          'message': msg,
        });
      }

      await _sendJson(request.response, HttpStatus.created, <String, dynamic>{
        'message': msg,
      });
      return;
    }

    if (method == 'DELETE' && match != null) {
      final String convId = Uri.decodeComponent(match.group(1)!);
      final Map<String, dynamic>? conv = storage.findConversationById(convId);
      if (conv == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Conversation not found'},
        );
        return;
      }

      final List<String> participants = (conv['participants'] as List<dynamic>)
          .cast<String>();
      if (!participants.contains(myId)) {
        await _sendJson(
          request.response,
          HttpStatus.forbidden,
          <String, dynamic>{'error': 'Not a participant in this chat'},
        );
        return;
      }

      storage.clearConversationMessages(convId);
      for (final String uid in participants) {
        wsHub.sendToUser(uid, <String, dynamic>{
          'type': 'chat_cleared',
          'conversationId': convId,
        });
      }

      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'ok': true,
        'conversationId': convId,
      });
      return;
    }

    final RegExp singleMsgRoute = RegExp(
      r'^/api/chats/([^/]+)/messages/([^/]+)$',
    );
    final RegExpMatch? singleMatch = singleMsgRoute.firstMatch(path);
    if (method == 'DELETE' && singleMatch != null) {
      final String convId = Uri.decodeComponent(singleMatch.group(1)!);
      final String msgId = Uri.decodeComponent(singleMatch.group(2)!);
      final Map<String, dynamic>? conv = storage.findConversationById(convId);
      if (conv == null) {
        await _sendJson(
          request.response,
          HttpStatus.notFound,
          <String, dynamic>{'error': 'Conversation not found'},
        );
        return;
      }

      final List<String> participants = (conv['participants'] as List<dynamic>)
          .cast<String>();
      if (!participants.contains(myId)) {
        await _sendJson(
          request.response,
          HttpStatus.forbidden,
          <String, dynamic>{'error': 'Not a participant in this chat'},
        );
        return;
      }

      storage.deleteConversationMessage(convId, msgId);
      for (final String uid in participants) {
        wsHub.sendToUser(uid, <String, dynamic>{
          'type': 'message_deleted',
          'conversationId': convId,
          'messageId': msgId,
        });
      }

      await _sendJson(request.response, HttpStatus.ok, <String, dynamic>{
        'ok': true,
        'conversationId': convId,
        'messageId': msgId,
      });
      return;
    }
  }

  if (method == 'GET' && !path.startsWith('/api/')) {
    final bool served = await _tryServeStaticWeb(request.response, path);
    if (served) return;
  }

  await _sendJson(request.response, HttpStatus.notFound, <String, dynamic>{
    'error': 'Not found',
  });
}

Future<bool> _tryServeStaticWeb(HttpResponse response, String reqPath) async {
  final Directory webDir = Directory('build/web');
  if (!webDir.existsSync()) return false;

  String rel = reqPath == '/'
      ? 'index.html'
      : reqPath.replaceFirst(RegExp(r'^/+'), '');
  if (rel.contains('..')) return false;

  File file = File('${webDir.path}/$rel');
  if (!file.existsSync() || FileSystemEntity.isDirectorySync(file.path)) {
    file = File('${webDir.path}/index.html');
    rel = 'index.html';
  }
  if (!file.existsSync()) return false;

  response.statusCode = HttpStatus.ok;
  response.headers.contentType = _contentTypeFor(rel);
  final String lowerRel = rel.toLowerCase();
  if (lowerRel.endsWith('.html') ||
      lowerRel.endsWith('.js') ||
      lowerRel.endsWith('.mjs') ||
      lowerRel.endsWith('.json')) {
    response.headers.set(
      HttpHeaders.cacheControlHeader,
      'no-cache, no-store, must-revalidate',
    );
  }
  await response.addStream(file.openRead());
  await response.close();
  return true;
}

ContentType _contentTypeFor(String path) {
  final String lower = path.toLowerCase();
  if (lower.endsWith('.html')) return ContentType.html;
  if (lower.endsWith('.js') || lower.endsWith('.mjs')) {
    return ContentType('application', 'javascript', charset: 'utf-8');
  }
  if (lower.endsWith('.css'))
    return ContentType('text', 'css', charset: 'utf-8');
  if (lower.endsWith('.json')) return ContentType.json;
  if (lower.endsWith('.png')) return ContentType('image', 'png');
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return ContentType('image', 'jpeg');
  }
  if (lower.endsWith('.gif')) return ContentType('image', 'gif');
  if (lower.endsWith('.webp')) return ContentType('image', 'webp');
  if (lower.endsWith('.svg')) return ContentType('image', 'svg+xml');
  if (lower.endsWith('.mp4')) return ContentType('video', 'mp4');
  if (lower.endsWith('.webm')) return ContentType('video', 'webm');
  if (lower.endsWith('.mov')) return ContentType('video', 'quicktime');
  if (lower.endsWith('.m4a') || lower.endsWith('.aac')) {
    return ContentType('audio', 'mp4');
  }
  if (lower.endsWith('.wav')) return ContentType('audio', 'wav');
  if (lower.endsWith('.ogg') || lower.endsWith('.opus')) {
    return ContentType('audio', 'ogg');
  }
  if (lower.endsWith('.weba')) return ContentType('audio', 'webm');
  if (lower.endsWith('.mp3')) return ContentType('audio', 'mpeg');
  if (lower.endsWith('.pdf')) return ContentType('application', 'pdf');
  if (lower.endsWith('.txt') ||
      lower.endsWith('.md') ||
      lower.endsWith('.log') ||
      lower.endsWith('.yaml') ||
      lower.endsWith('.yml')) {
    return ContentType.text;
  }
  if (lower.endsWith('.csv'))
    return ContentType('text', 'csv', charset: 'utf-8');
  if (lower.endsWith('.xml'))
    return ContentType('application', 'xml', charset: 'utf-8');
  if (lower.endsWith('.zip')) return ContentType('application', 'zip');
  if (lower.endsWith('.docx')) {
    return ContentType(
      'application',
      'vnd.openxmlformats-officedocument.wordprocessingml.document',
    );
  }
  if (lower.endsWith('.xlsx')) {
    return ContentType(
      'application',
      'vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
  }
  if (lower.endsWith('.pptx')) {
    return ContentType(
      'application',
      'vnd.openxmlformats-officedocument.presentationml.presentation',
    );
  }
  if (lower.endsWith('.wasm')) return ContentType('application', 'wasm');
  if (lower.endsWith('.ttf')) return ContentType('font', 'ttf');
  if (lower.endsWith('.otf')) return ContentType('font', 'otf');
  if (lower.endsWith('.woff2')) return ContentType('font', 'woff2');
  return ContentType.binary;
}

String _formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

const List<int> _kLevelThresholds = <int>[
  1,
  8,
  18,
  34,
  56,
  90,
  140,
  220,
  340,
  530,
  820,
  1260,
  1920,
  2840,
  4340,
  6420,
  9280,
  13500,
  19400,
  27800,
  39600,
  54600,
  75800,
  105000,
  144000,
  196000,
  265000,
  357000,
  478000,
  637000,
  845000,
  1120000,
  1470000,
  1920000,
  2500000,
  3230000,
  4180000,
  5430000,
  6890000,
  8780000,
  11200000,
  14100000,
  17500000,
  22300000,
  30000000,
  37500000,
  47500000,
  60000000,
  75000000,
  97500000,
];

int _levelFromXp(int xp) {
  if (xp <= 0) return 0;
  int level = 0;
  for (int i = 0; i < _kLevelThresholds.length; i++) {
    if (xp >= _kLevelThresholds[i]) {
      level = i + 1;
    } else {
      break;
    }
  }
  return level.clamp(0, 50);
}

bool _isAdminUser(Map<String, dynamic> user) {
  if (user['isAdmin'] == true || user['role'] == 'admin') return true;
  final String name = (user['name'] as String? ?? '').toLowerCase();
  final String handle = (user['handle'] as String? ?? '').toLowerCase();
  return name.contains('masood') || handle.contains('masood');
}

Map<String, dynamic> _publicUser(Map<String, dynamic> user) {
  final int xp = (user['xp'] as num?)?.toInt() ?? 0;
  return <String, dynamic>{
    'id': user['id'],
    'name': user['name'],
    'phone': user['phone'] ?? '',
    'email': user['email'],
    'handle': user['handle'],
    'bio': user['bio'] ?? '',
    'avatarUrl': user['avatarUrl'] ?? '',
    'createdAt': user['createdAt'],
    'twoStepEnabled': user['twoStepEnabled'] == true,
    'coins': (user['coins'] as num?)?.toInt() ?? 500,
    'xp': xp,
    'level': _levelFromXp(xp),
    'isVerified': user['isVerified'] == true,
    'verifiedTier': user['verifiedTier'] ?? '',
    'isAdmin': _isAdminUser(user),
    'liveIdVerified': user['liveIdVerified'] == true,
    'liveProfileReady': user['liveProfileReady'] == true,
    'liveDisplayName': user['liveDisplayName'] ?? '',
    'liveUsername': user['liveUsername'] ?? '',
    'liveAvatarUrl': user['liveAvatarUrl'] ?? '',
    'liveEmail': user['liveEmail'] ?? '',
    'livePhone': user['livePhone'] ?? '',
    'liveRegion': user['liveRegion'] ?? 'Qatar',
    'liveBio': user['liveBio'] ?? '',
    'dob': user['dob'] ?? '',
    'region': user['region'] ?? '',
    'cnic': user['cnic'] ?? '',
    'friendsCount': (user['friendsCount'] as num?)?.toInt() ?? 0,
    'followersCount': (user['followersCount'] as num?)?.toInt() ?? 0,
  };
}

String _normalizePhone(String raw) {
  return raw.trim().replaceAll(RegExp(r'[\s\-\(\)]'), '');
}

String _normalizeCnic(String raw) {
  return raw.trim().replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase();
}

String? _extractBearerToken(HttpRequest request) {
  final String? header = request.headers.value('authorization');
  if (header == null) return null;
  if (!header.toLowerCase().startsWith('bearer ')) return null;
  final String token = header.substring(7).trim();
  return token.isEmpty ? null : token;
}

Future<Map<String, dynamic>?> _readJsonBody(HttpRequest request) async {
  try {
    final String raw = await utf8.decoder.bind(request).join();
    if (raw.trim().isEmpty) return null;
    final dynamic decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    return null;
  } catch (_) {
    return null;
  }
}

Future<void> _sendJson(
  HttpResponse response,
  int statusCode,
  Map<String, dynamic> payload,
) async {
  response.statusCode = statusCode;
  response.headers.contentType = ContentType.json;
  response.write(jsonEncode(payload));
  await response.close();
}

bool _isValidEmail(String email) {
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
}

final Random _secureRandom = Random.secure();

String _randomHex(int byteLength) {
  final StringBuffer sb = StringBuffer();
  for (int i = 0; i < byteLength; i++) {
    sb.write(_secureRandom.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return sb.toString();
}

String _hashPassword(String password, String salt) {
  List<int> bytes = utf8.encode('$salt:$password');
  for (int i = 0; i < 10000; i++) {
    bytes = _sha256Bytes(bytes);
  }
  return bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
}

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  int diff = 0;
  for (int i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

class _WsHub {
  final Map<String, Set<WebSocket>> _clients = <String, Set<WebSocket>>{};
  final Map<String, DateTime> _lastActiveAt = <String, DateTime>{};
  static const Duration _activityWindow = Duration(seconds: 90);

  void register(String userId, WebSocket socket) {
    _clients.putIfAbsent(userId, () => <WebSocket>{}).add(socket);
    _lastActiveAt[userId] = DateTime.now().toUtc();
  }

  void unregister(String userId, WebSocket socket) {
    final Set<WebSocket>? set = _clients[userId];
    if (set == null) return;
    set.remove(socket);
    if (set.isEmpty) {
      _clients.remove(userId);
      _lastActiveAt.remove(userId);
    }
  }

  bool _isActiveRecently(String userId, DateTime now) {
    final DateTime? ts = _lastActiveAt[userId];
    if (ts == null) return false;
    return now.difference(ts) <= _activityWindow;
  }

  bool markActive(String userId) {
    final DateTime now = DateTime.now().toUtc();
    final bool wasOnline =
        _clients.containsKey(userId) || _isActiveRecently(userId, now);
    _lastActiveAt[userId] = now;
    return !wasOnline;
  }

  void sendToSocket(WebSocket socket, Map<String, dynamic> payload) {
    try {
      if (socket.readyState == WebSocket.open) {
        socket.add(jsonEncode(payload));
      }
    } catch (_) {}
  }

  int sendToOtherDevices(
    String userId,
    WebSocket excludeSocket,
    Map<String, dynamic> payload,
  ) {
    final Set<WebSocket>? set = _clients[userId];
    if (set == null || set.isEmpty) return 0;
    final String encoded = jsonEncode(payload);
    final List<WebSocket> dead = <WebSocket>[];
    int sent = 0;
    for (final WebSocket ws in set) {
      if (identical(ws, excludeSocket)) continue;
      try {
        if (ws.readyState == WebSocket.open) {
          ws.add(encoded);
          sent++;
        } else {
          dead.add(ws);
        }
      } catch (_) {
        dead.add(ws);
      }
    }
    for (final WebSocket ws in dead) {
      unregister(userId, ws);
    }
    return sent;
  }

  void sendToUser(String userId, Map<String, dynamic> payload) {
    final Set<WebSocket>? set = _clients[userId];
    if (set == null || set.isEmpty) return;
    final String encoded = jsonEncode(payload);
    final List<WebSocket> dead = <WebSocket>[];
    for (final WebSocket ws in set) {
      try {
        if (ws.readyState == WebSocket.open) {
          ws.add(encoded);
        } else {
          dead.add(ws);
        }
      } catch (_) {
        dead.add(ws);
      }
    }
    for (final WebSocket ws in dead) {
      unregister(userId, ws);
    }
  }

  void broadcast(Map<String, dynamic> payload) {
    final List<String> userIds = _clients.keys.toList();
    for (final String uid in userIds) {
      sendToUser(uid, payload);
    }
  }

  List<String> get onlineUserIds {
    final DateTime now = DateTime.now().toUtc();
    _lastActiveAt.removeWhere(
      (String uid, DateTime ts) =>
          !_clients.containsKey(uid) && now.difference(ts) > _activityWindow,
    );
    return <String>{..._clients.keys, ..._lastActiveAt.keys}.toList();
  }

  void broadcastPresence() {
    broadcast(<String, dynamic>{
      'type': 'presence',
      'onlineUserIds': onlineUserIds,
    });
  }
}

class _AuthStorage {
  _AuthStorage({
    required this.usersFile,
    required this.sessionsFile,
    required this.conversationsFile,
    required this.channelsFile,
  }) {
    _load();
  }

  final File usersFile;
  final File sessionsFile;
  final File conversationsFile;
  final File channelsFile;

  final List<Map<String, dynamic>> _users = <Map<String, dynamic>>[];
  final Map<String, String> _sessions = <String, String>{};
  final Map<String, Map<String, dynamic>> _otpCodes =
      <String, Map<String, dynamic>>{};
  final List<Map<String, dynamic>> _conversations = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> _channels = <Map<String, dynamic>>[];

  String generateOtp(String phone) {
    final Random rng = Random.secure();
    final String code = (100000 + rng.nextInt(900000)).toString();
    _otpCodes[phone] = <String, dynamic>{
      'code': code,
      'expiresAt': DateTime.now().toUtc().add(const Duration(minutes: 5)),
    };
    return code;
  }

  bool verifyOtp(String phone, String otp) {
    final Map<String, dynamic>? entry = _otpCodes[phone];
    if (entry == null) return false;
    final DateTime expiresAt = entry['expiresAt'] as DateTime;
    if (DateTime.now().toUtc().isAfter(expiresAt)) {
      _otpCodes.remove(phone);
      return false;
    }
    if (entry['code'] != otp) return false;
    _otpCodes.remove(phone);
    return true;
  }

  final Map<String, dynamic> _voiceLounge = <String, dynamic>{
    'id': 'lounge_main',
    'title': 'Live Voice Lounge',
    'hostId': '',
    'notice': 'Welcome to CalyxChat Voice Lounge! Be respectful & have fun.',
    'seatCount': 8,
    'roomLevel': 1,
    'roomXp': 0,
    'themeId': 'emerald',
    'pinCode': '',
    'friendsOnly': false,
    'slowModeSeconds': 0,
    'blockedWords': <String>[],
    'adminIds': <String>[],
    'bannedIds': <String>[],
    'micQueueIds': <String>[],
    'participantIds': <String>[],
    'seats': List<Map<String, dynamic>>.generate(
      16,
      (int i) => <String, dynamic>{
        'index': i,
        'userId': '',
        'isLocked': false,
        'isMuted': false,
        'isHost': i == 0,
        'diamondsReceived': 0,
        'timerEndsAtMs': 0,
      },
    ),
    'messages': <Map<String, dynamic>>[],
    'redPackets': <Map<String, dynamic>>[],
    'treasureProgress': 0,
    'bgmTitle': 'Chill Lo-fi',
    'bgmPlaying': false,
    'bgmVolume': 0.4,
    'voiceEffect': 'Natural',
    'pk': null,
    'scheduledEvents': <Map<String, dynamic>>[],
    'fanClubMembers': <String>[],
    'cpPairs': <String, String>{},
    'familyName': 'Calyx Royals',
    'familyPoints': 1250,
  };

  Map<String, dynamic> getVoiceLounge() {
    final List<String> ids = (_voiceLounge['participantIds'] as List<dynamic>)
        .cast<String>();
    final List<Map<String, dynamic>> participants = <Map<String, dynamic>>[];
    for (final String uid in ids) {
      final Map<String, dynamic>? u = findUserById(uid);
      if (u != null) {
        participants.add(_publicUser(u));
      }
    }
    final List<dynamic> rawSeats =
        _voiceLounge['seats'] as List<dynamic>? ?? <dynamic>[];
    final List<Map<String, dynamic>> hydratedSeats = <Map<String, dynamic>>[];
    for (final dynamic item in rawSeats) {
      if (item is! Map) continue;
      final Map<String, dynamic> s = Map<String, dynamic>.from(item);
      final String uid = s['userId'] as String? ?? '';
      final Map<String, dynamic>? u = uid.isNotEmpty ? findUserById(uid) : null;
      hydratedSeats.add(<String, dynamic>{
        ...s,
        'user': u != null ? _publicUser(u) : null,
      });
    }
    final String hostId = _voiceLounge['hostId'] as String? ?? '';
    final Map<String, dynamic>? hostUser =
        hostId.isNotEmpty ? findUserById(hostId) : null;
    return <String, dynamic>{
      'id': _voiceLounge['id'],
      'title': _voiceLounge['title'],
      'hostId': hostId,
      'hostName': hostUser?['name'] ?? 'Host',
      'notice': _voiceLounge['notice'],
      'seatCount': _voiceLounge['seatCount'],
      'roomLevel': _voiceLounge['roomLevel'],
      'roomXp': _voiceLounge['roomXp'],
      'themeId': _voiceLounge['themeId'],
      'pinCode': _voiceLounge['pinCode'],
      'friendsOnly': _voiceLounge['friendsOnly'],
      'slowModeSeconds': _voiceLounge['slowModeSeconds'],
      'blockedWords': _voiceLounge['blockedWords'],
      'adminIds': _voiceLounge['adminIds'],
      'bannedIds': _voiceLounge['bannedIds'],
      'micQueueIds': _voiceLounge['micQueueIds'],
      'participants': participants,
      'seats': hydratedSeats,
      'messages': _voiceLounge['messages'],
      'redPackets': _voiceLounge['redPackets'],
      'treasureProgress': _voiceLounge['treasureProgress'],
      'bgmTitle': _voiceLounge['bgmTitle'],
      'bgmPlaying': _voiceLounge['bgmPlaying'],
      'bgmVolume': _voiceLounge['bgmVolume'],
      'voiceEffect': _voiceLounge['voiceEffect'],
      'pk': _voiceLounge['pk'],
      'scheduledEvents': _voiceLounge['scheduledEvents'],
      'fanClubMembers': _voiceLounge['fanClubMembers'],
      'cpPairs': _voiceLounge['cpPairs'],
      'familyName': _voiceLounge['familyName'],
      'familyPoints': _voiceLounge['familyPoints'],
    };
  }

  void _appendLoungeSystemMsg(String text) {
    final List<Map<String, dynamic>> msgs =
        (_voiceLounge['messages'] as List<dynamic>).cast<Map<String, dynamic>>();
    msgs.add(<String, dynamic>{
      'id': 'vl_${DateTime.now().microsecondsSinceEpoch}',
      'senderId': 'system',
      'senderName': 'System',
      'text': text,
      'timestamp': DateTime.now().toUtc().toIso8601String().substring(11, 16),
      'isSystem': true,
    });
    if (msgs.length > 80) {
      msgs.removeRange(0, msgs.length - 80);
    }
  }

  Map<String, dynamic> joinVoiceLounge(String userId) {
    final List<String> banned = (_voiceLounge['bannedIds'] as List<dynamic>)
        .cast<String>();
    if (banned.contains(userId)) {
      return getVoiceLounge();
    }
    final List<String> ids = (_voiceLounge['participantIds'] as List<dynamic>)
        .cast<String>();
    final bool isNew = !ids.contains(userId);
    if (isNew) {
      ids.add(userId);
    }
    if ((_voiceLounge['hostId'] as String? ?? '').isEmpty) {
      _voiceLounge['hostId'] = userId;
      final List<dynamic> seats = _voiceLounge['seats'] as List<dynamic>;
      if (seats.isNotEmpty) {
        (seats[0] as Map<String, dynamic>)['userId'] = userId;
        (seats[0] as Map<String, dynamic>)['isHost'] = true;
      }
    }
    if (isNew) {
      final Map<String, dynamic>? u = findUserById(userId);
      final String name = (u?['name'] as String? ?? 'Guest').trim();
      _appendLoungeSystemMsg('Welcome $name to the Voice Lounge!');
    }
    return getVoiceLounge();
  }

  bool leaveVoiceLounge(String userId) {
    final List<String> ids = (_voiceLounge['participantIds'] as List<dynamic>)
        .cast<String>();
    final List<dynamic> seats = _voiceLounge['seats'] as List<dynamic>;
    for (final dynamic item in seats) {
      if (item is Map<String, dynamic> && item['userId'] == userId) {
        item['userId'] = '';
        item['isMuted'] = false;
        item['timerEndsAtMs'] = 0;
      }
    }
    (_voiceLounge['micQueueIds'] as List<dynamic>).remove(userId);
    if (_voiceLounge['hostId'] == userId && ids.length > 1) {
      final String nextHost = ids.firstWhere(
        (String id) => id != userId,
        orElse: () => '',
      );
      _voiceLounge['hostId'] = nextHost;
    } else if (ids.length <= 1 && ids.contains(userId)) {
      _voiceLounge['hostId'] = '';
    }
    return ids.remove(userId);
  }

  Map<String, dynamic> renameVoiceLounge(String title) {
    _voiceLounge['title'] = title;
    return getVoiceLounge();
  }

  Map<String, dynamic> applyVoiceLoungeAction(
    String actorId,
    Map<String, dynamic> body,
  ) {
    final String action = (body['action'] as String? ?? '').trim();
    final List<dynamic> seats = _voiceLounge['seats'] as List<dynamic>;
    final Map<String, dynamic>? actor = findUserById(actorId);
    final String actorName = (actor?['name'] as String? ?? 'User').trim();

    switch (action) {
      case 'set_seat_count':
        final int count = (body['seatCount'] as num?)?.toInt() ?? 8;
        _voiceLounge['seatCount'] = count.clamp(8, 16);
      case 'take_seat':
        final int idx = (body['seatIndex'] as num?)?.toInt() ?? 0;
        final String targetId =
            (body['userId'] as String? ?? '').trim().isNotEmpty
                ? (body['userId'] as String).trim()
                : actorId;
        if (idx >= 0 && idx < seats.length) {
          final Map<String, dynamic> seat = seats[idx] as Map<String, dynamic>;
          if (seat['isLocked'] != true &&
              (seat['userId'] as String? ?? '').isEmpty) {
            for (final dynamic s in seats) {
              if (s is Map<String, dynamic> && s['userId'] == targetId) {
                s['userId'] = '';
                s['isMuted'] = false;
                s['timerEndsAtMs'] = 0;
              }
            }
            seat['userId'] = targetId;
            seat['isMuted'] = false;
            (_voiceLounge['micQueueIds'] as List<dynamic>).remove(targetId);
          }
        }
      case 'leave_seat':
        final int idx = (body['seatIndex'] as num?)?.toInt() ?? -1;
        if (idx >= 0 && idx < seats.length) {
          final Map<String, dynamic> seat = seats[idx] as Map<String, dynamic>;
          seat['userId'] = '';
          seat['isMuted'] = false;
          seat['timerEndsAtMs'] = 0;
        } else {
          for (final dynamic s in seats) {
            if (s is Map<String, dynamic> && s['userId'] == actorId) {
              s['userId'] = '';
              s['isMuted'] = false;
              s['timerEndsAtMs'] = 0;
            }
          }
        }
      case 'toggle_seat_lock':
        final int idx = (body['seatIndex'] as num?)?.toInt() ?? -1;
        if (idx >= 0 && idx < seats.length) {
          final Map<String, dynamic> seat = seats[idx] as Map<String, dynamic>;
          seat['isLocked'] = !(seat['isLocked'] == true);
        }
      case 'toggle_seat_mute':
        final int idx = (body['seatIndex'] as num?)?.toInt() ?? -1;
        if (idx >= 0 && idx < seats.length) {
          final Map<String, dynamic> seat = seats[idx] as Map<String, dynamic>;
          seat['isMuted'] = !(seat['isMuted'] == true);
        }
      case 'set_seat_timer':
        final int idx = (body['seatIndex'] as num?)?.toInt() ?? -1;
        final int secs = (body['seconds'] as num?)?.toInt() ?? 0;
        if (idx >= 0 && idx < seats.length) {
          final Map<String, dynamic> seat = seats[idx] as Map<String, dynamic>;
          seat['timerEndsAtMs'] = secs > 0
              ? DateTime.now().millisecondsSinceEpoch + secs * 1000
              : 0;
        }
      case 'request_mic':
        final List<String> q = (_voiceLounge['micQueueIds'] as List<dynamic>)
            .cast<String>();
        if (!q.contains(actorId)) {
          q.add(actorId);
          _appendLoungeSystemMsg('$actorName raised hand for mic.');
        }
      case 'cancel_mic_request':
        (_voiceLounge['micQueueIds'] as List<dynamic>).remove(actorId);
      case 'accept_mic_request':
        final String targetId = (body['userId'] as String? ?? '').trim();
        (_voiceLounge['micQueueIds'] as List<dynamic>).remove(targetId);
        if (targetId.isNotEmpty) {
          for (int i = 0; i < (_voiceLounge['seatCount'] as int); i++) {
            final Map<String, dynamic> seat = seats[i] as Map<String, dynamic>;
            if (seat['isLocked'] != true &&
                (seat['userId'] as String? ?? '').isEmpty) {
              seat['userId'] = targetId;
              seat['isMuted'] = false;
              break;
            }
          }
        }
      case 'toggle_admin':
        final String targetId = (body['userId'] as String? ?? '').trim();
        final List<String> admins = (_voiceLounge['adminIds'] as List<dynamic>)
            .cast<String>();
        if (targetId.isNotEmpty) {
          if (admins.contains(targetId)) {
            admins.remove(targetId);
          } else {
            admins.add(targetId);
          }
        }
      case 'kick_user':
        final String targetId = (body['userId'] as String? ?? '').trim();
        if (targetId.isNotEmpty) {
          leaveVoiceLounge(targetId);
          _appendLoungeSystemMsg('A user was removed from the room.');
        }
      case 'ban_user':
        final String targetId = (body['userId'] as String? ?? '').trim();
        if (targetId.isNotEmpty) {
          leaveVoiceLounge(targetId);
          final List<String> banned =
              (_voiceLounge['bannedIds'] as List<dynamic>).cast<String>();
          if (!banned.contains(targetId)) banned.add(targetId);
        }
      case 'unban_user':
        final String targetId = (body['userId'] as String? ?? '').trim();
        (_voiceLounge['bannedIds'] as List<dynamic>).remove(targetId);
      case 'set_security':
        if (body.containsKey('pinCode')) {
          _voiceLounge['pinCode'] = (body['pinCode'] as String? ?? '').trim();
        }
        if (body.containsKey('friendsOnly')) {
          _voiceLounge['friendsOnly'] = body['friendsOnly'] == true;
        }
        if (body.containsKey('slowModeSeconds')) {
          _voiceLounge['slowModeSeconds'] =
              (body['slowModeSeconds'] as num?)?.toInt() ?? 0;
        }
        if (body['blockedWords'] is List) {
          _voiceLounge['blockedWords'] = (body['blockedWords'] as List<dynamic>)
              .map((dynamic e) => e.toString().trim().toLowerCase())
              .where((String e) => e.isNotEmpty)
              .toList();
        }
      case 'set_notice':
        _voiceLounge['notice'] = (body['notice'] as String? ?? '').trim();
      case 'set_theme':
        _voiceLounge['themeId'] = (body['themeId'] as String? ?? 'emerald');
      case 'set_bgm':
        if (body.containsKey('bgmTitle')) {
          _voiceLounge['bgmTitle'] = body['bgmTitle'] as String? ?? 'Chill Lo-fi';
        }
        if (body.containsKey('bgmPlaying')) {
          _voiceLounge['bgmPlaying'] = body['bgmPlaying'] == true;
        }
        if (body.containsKey('bgmVolume')) {
          _voiceLounge['bgmVolume'] =
              (body['bgmVolume'] as num?)?.toDouble() ?? 0.4;
        }
      case 'set_voice_effect':
        _voiceLounge['voiceEffect'] =
            body['voiceEffect'] as String? ?? 'Natural';
      case 'send_chat':
        final String rawText = (body['text'] as String? ?? '').trim();
        if (rawText.isNotEmpty) {
          final List<String> blocked =
              (_voiceLounge['blockedWords'] as List<dynamic>).cast<String>();
          String clean = rawText;
          for (final String w in blocked) {
            if (w.isNotEmpty) {
              clean = clean.replaceAll(
                RegExp(RegExp.escape(w), caseSensitive: false),
                '***',
              );
            }
          }
          final List<Map<String, dynamic>> msgs =
              (_voiceLounge['messages'] as List<dynamic>)
                  .cast<Map<String, dynamic>>();
          msgs.add(<String, dynamic>{
            'id': 'vl_${DateTime.now().microsecondsSinceEpoch}',
            'senderId': actorId,
            'senderName': actorName,
            'senderAvatar': actor?['avatarUrl'] ?? '',
            'text': clean,
            'timestamp': DateTime.now().toUtc().toIso8601String().substring(11, 16),
            'wealthLevel': (body['wealthLevel'] as num?)?.toInt() ?? 1,
            'svipLevel': (body['svipLevel'] as num?)?.toInt() ?? 0,
            'fanBadge': body['fanBadge'] as String? ?? '',
            'isSystem': false,
          });
          if (msgs.length > 80) msgs.removeRange(0, msgs.length - 80);
        }
      case 'send_gift':
        final int idx = (body['recipientSeatIndex'] as num?)?.toInt() ?? 0;
        final int diamonds = (body['diamonds'] as num?)?.toInt() ?? 10;
        final String giftName = (body['giftName'] as String? ?? 'Gift').trim();
        if (idx >= 0 && idx < seats.length) {
          final Map<String, dynamic> seat = seats[idx] as Map<String, dynamic>;
          seat['diamondsReceived'] =
              ((seat['diamondsReceived'] as num?)?.toInt() ?? 0) + diamonds;
        }
        final int xp = ((_voiceLounge['roomXp'] as num?)?.toInt() ?? 0) + diamonds;
        _voiceLounge['roomXp'] = xp;
        _voiceLounge['roomLevel'] = 1 + (xp ~/ 200);
        final int chest =
            (((_voiceLounge['treasureProgress'] as num?)?.toInt() ?? 0) +
                    (diamonds ~/ 2).clamp(5, 35))
                .clamp(0, 100);
        _voiceLounge['treasureProgress'] = chest;
        if (_voiceLounge['pk'] is Map<String, dynamic>) {
          final Map<String, dynamic> pk =
              _voiceLounge['pk'] as Map<String, dynamic>;
          if (pk['active'] == true) {
            final String side = body['pkSide'] as String? ?? 'left';
            if (side == 'right') {
              pk['rightPoints'] =
                  ((pk['rightPoints'] as num?)?.toInt() ?? 0) + diamonds;
            } else {
              pk['leftPoints'] =
                  ((pk['leftPoints'] as num?)?.toInt() ?? 0) + diamonds;
            }
          }
        }
        _appendLoungeSystemMsg(
          '$actorName sent $giftName ($diamonds Diamonds)!',
        );
      case 'drop_red_packet':
        final int total = (body['totalDiamonds'] as num?)?.toInt() ?? 100;
        final int claims = (body['maxClaims'] as num?)?.toInt() ?? 5;
        final List<Map<String, dynamic>> packets =
            (_voiceLounge['redPackets'] as List<dynamic>)
                .cast<Map<String, dynamic>>();
        packets.add(<String, dynamic>{
          'id': 'rp_${DateTime.now().microsecondsSinceEpoch}',
          'senderName': actorName,
          'totalDiamonds': total,
          'remainingDiamonds': total,
          'maxClaims': claims,
          'claimedUserIds': <String>[],
        });
        _appendLoungeSystemMsg(
          '$actorName dropped a Red Packet ($total Diamonds)!',
        );
      case 'claim_red_packet':
        final String pid = (body['packetId'] as String? ?? '').trim();
        final List<Map<String, dynamic>> packets =
            (_voiceLounge['redPackets'] as List<dynamic>)
                .cast<Map<String, dynamic>>();
        for (final Map<String, dynamic> p in packets) {
          if (p['id'] == pid) {
            final List<String> claimed =
                (p['claimedUserIds'] as List<dynamic>).cast<String>();
            final int rem = (p['remainingDiamonds'] as num?)?.toInt() ?? 0;
            final int maxC = (p['maxClaims'] as num?)?.toInt() ?? 1;
            if (!claimed.contains(actorId) && rem > 0 && claimed.length < maxC) {
              final int leftSlots = maxC - claimed.length;
              final int share = leftSlots <= 1 ? rem : (rem ~/ leftSlots).clamp(1, rem);
              claimed.add(actorId);
              p['remainingDiamonds'] = rem - share;
              _appendLoungeSystemMsg(
                '$actorName claimed $share Diamonds from Red Packet!',
              );
            }
          }
        }
      case 'claim_treasure':
        if (((_voiceLounge['treasureProgress'] as num?)?.toInt() ?? 0) >= 100) {
          _voiceLounge['treasureProgress'] = 0;
          _appendLoungeSystemMsg('$actorName opened the Room Treasure Box!');
        }
      case 'start_pk':
        final int dur = (body['durationSeconds'] as num?)?.toInt() ?? 180;
        _voiceLounge['pk'] = <String, dynamic>{
          'active': true,
          'leftLabel': body['leftLabel'] as String? ?? 'Team Emerald',
          'rightLabel': body['rightLabel'] as String? ?? 'Team Gold',
          'leftPoints': 0,
          'rightPoints': 0,
          'endsAtMs': DateTime.now().millisecondsSinceEpoch + dur * 1000,
        };
        _appendLoungeSystemMsg('Voice PK Battle started!');
      case 'stop_pk':
        _voiceLounge['pk'] = null;
        _appendLoungeSystemMsg('Voice PK Battle ended.');
      case 'join_fan_club':
        final List<String> fans =
            (_voiceLounge['fanClubMembers'] as List<dynamic>).cast<String>();
        if (!fans.contains(actorId)) {
          fans.add(actorId);
          _appendLoungeSystemMsg('$actorName joined the Host Fan Club!');
        }
      case 'pair_cp':
        final String targetId = (body['targetUserId'] as String? ?? '').trim();
        if (targetId.isNotEmpty) {
          final Map<String, String> cps =
              (_voiceLounge['cpPairs'] as Map<dynamic, dynamic>)
                  .map((dynamic k, dynamic v) => MapEntry(k.toString(), v.toString()));
          cps[actorId] = targetId;
          _voiceLounge['cpPairs'] = cps;
          _appendLoungeSystemMsg('$actorName paired a CP/Bestie badge!');
        }
      case 'set_family':
        final String fname = (body['familyName'] as String? ?? '').trim();
        if (fname.isNotEmpty) _voiceLounge['familyName'] = fname;
        final int pts = (body['addPoints'] as num?)?.toInt() ?? 0;
        _voiceLounge['familyPoints'] =
            ((_voiceLounge['familyPoints'] as num?)?.toInt() ?? 0) + pts;
      case 'schedule_event':
        final String title = (body['title'] as String? ?? '').trim();
        final int atMs = (body['scheduledAtMs'] as num?)?.toInt() ?? 0;
        if (title.isNotEmpty && atMs > 0) {
          final List<Map<String, dynamic>> evs =
              (_voiceLounge['scheduledEvents'] as List<dynamic>)
                  .cast<Map<String, dynamic>>();
          evs.add(<String, dynamic>{
            'id': 'ev_${DateTime.now().microsecondsSinceEpoch}',
            'title': title,
            'hostName': actorName,
            'scheduledAtMs': atMs,
          });
          _appendLoungeSystemMsg('Scheduled event: $title');
        }
    }
    return getVoiceLounge();
  }

  final List<Map<String, dynamic>> _liveRooms = <Map<String, dynamic>>[];

  Map<String, dynamic>? _findLiveRoom(String roomId) {
    for (final Map<String, dynamic> r in _liveRooms) {
      if (r['id'] == roomId) return r;
    }
    return null;
  }

  Map<String, dynamic> _serializeLiveRoom(Map<String, dynamic> room) {
    final List<Map<String, dynamic>> rawSeats = (room['seats'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final List<Map<String, dynamic>> seats = <Map<String, dynamic>>[];
    for (final Map<String, dynamic> s in rawSeats) {
      final String? uid = s['userId'] as String?;
      final Map<String, dynamic>? u = uid == null ? null : findUserById(uid);
      seats.add(<String, dynamic>{
        'index': s['index'],
        'user': u == null ? null : _publicUser(u),
        'locked': s['locked'] == true,
        'muted': s['muted'] == true,
        'hostMuted': s['hostMuted'] == true,
        'videoOn': s['videoOn'] == true,
      });
    }

    final List<String> listenerIds = (room['listenerIds'] as List<dynamic>)
        .cast<String>();
    final List<Map<String, dynamic>> listeners = <Map<String, dynamic>>[];
    for (final String uid in listenerIds) {
      final Map<String, dynamic>? u = findUserById(uid);
      if (u != null) listeners.add(_publicUser(u));
    }

    final List<String> handIds = (room['handRaisedIds'] as List<dynamic>)
        .cast<String>();
    final List<Map<String, dynamic>> handRaised = <Map<String, dynamic>>[];
    for (final String uid in handIds) {
      final Map<String, dynamic>? u = findUserById(uid);
      if (u != null) handRaised.add(_publicUser(u));
    }

    final List<String> blockedIds =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    final List<Map<String, dynamic>> blockedUsers = <Map<String, dynamic>>[];
    for (final String uid in blockedIds) {
      final Map<String, dynamic>? u = findUserById(uid);
      if (u != null) blockedUsers.add(_publicUser(u));
    }

    final Map<String, dynamic>? host = findUserById(
      room['hostId'] as String? ?? '',
    );

    return <String, dynamic>{
      'id': room['id'],
      'title': room['title'],
      'hostId': room['hostId'],
      'hostName': host?['name'] ?? room['hostName'] ?? 'Host',
      'mode': room['mode'],
      'layout': room['layout'],
      'bigScreenUserId': room['bigScreenUserId'],
      'seats': seats,
      'listeners': listeners,
      'handRaised': handRaised,
      'blockedIds': blockedIds,
      'blockedUsers': blockedUsers,
      'moderatorIds': (room['moderatorIds'] as List<dynamic>? ?? <dynamic>[])
          .cast<String>(),
      'pk': Map<String, dynamic>.from(room['pk'] as Map<String, dynamic>),
      'messages': List<Map<String, dynamic>>.from(
        room['messages'] as List<dynamic>,
      ),
      'likes': (room['likes'] as num?)?.toInt() ?? 0,
      'coinsEarned': (room['coinsEarned'] as num?)?.toInt() ?? 0,
      'goals': (room['goals'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map((Map<String, dynamic> g) => Map<String, dynamic>.from(g))
          .toList(),
      'createdAt': room['createdAt'],
    };
  }

  Map<String, dynamic>? getLiveRoomIfHost(String roomId, String userId) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null || room['hostId'] != userId) return null;
    return _serializeLiveRoom(room);
  }

  bool isBlockedFromLiveRoom(String roomId, String userId) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return false;
    final List<String> blocked =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    return blocked.contains(userId);
  }

  Map<String, dynamic>? likeLiveRoom(String roomId) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    room['likes'] = ((room['likes'] as num?)?.toInt() ?? 0) + 1;
    return _serializeLiveRoom(room);
  }

  List<Map<String, dynamic>> getLiveRooms() {
    return _liveRooms.map(_serializeLiveRoom).toList();
  }

  Map<String, dynamic> createLiveRoom({
    required String hostId,
    required String title,
    required String mode,
    required String layout,
  }) {
    final Map<String, dynamic>? host = findUserById(hostId);
    final String roomId = 'live_${DateTime.now().millisecondsSinceEpoch}';
    final List<Map<String, dynamic>> seats =
        List<Map<String, dynamic>>.generate(
          13,
          (int i) => <String, dynamic>{
            'index': i,
            'userId': i == 0 ? hostId : null,
            'locked': false,
            'muted': false,
            'videoOn': i == 0 && mode == 'video',
          },
        );
    final Map<String, dynamic> room = <String, dynamic>{
      'id': roomId,
      'title': title,
      'hostId': hostId,
      'hostName': host?['name'] ?? 'Host',
      'mode': mode,
      'layout': layout,
      'bigScreenUserId': hostId,
      'seats': seats,
      'listenerIds': <String>[],
      'handRaisedIds': <String>[],
      'blockedIds': <String>[],
      'likes': 0,
      'coinsEarned': 0,
      'goals': <Map<String, dynamic>>[],
      'pk': <String, dynamic>{
        'active': layout == 'pk',
        'leftName': host?['name'] ?? 'Host',
        'rightName': 'Challenger',
        'leftScore': 0,
        'rightScore': 0,
        'endsAtMs': layout == 'pk'
            ? DateTime.now()
                  .add(const Duration(minutes: 3))
                  .millisecondsSinceEpoch
            : 0,
      },
      'messages': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'sys_${DateTime.now().millisecondsSinceEpoch}',
          'senderName': 'System',
          'text': '${host?['name'] ?? 'Host'} started the Live Room!',
          'createdAt': DateTime.now().toIso8601String(),
        },
      ],
      'createdAt': DateTime.now().toIso8601String(),
    };
    _liveRooms.insert(0, room);
    return _serializeLiveRoom(room);
  }

  Map<String, dynamic>? joinLiveRoom(
    String roomId,
    String userId, {
    bool asSpeaker = false,
  }) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    final List<String> blocked =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    if (blocked.contains(userId)) return null;
    final List<Map<String, dynamic>> seats = (room['seats'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final List<String> listeners = (room['listenerIds'] as List<dynamic>)
        .cast<String>();

    final bool alreadySeated = seats.any(
      (Map<String, dynamic> s) => s['userId'] == userId,
    );
    if (!alreadySeated) {
      if (asSpeaker && room['hostId'] == userId) {
        final Map<String, dynamic>? openSeat = seats
            .where(
              (Map<String, dynamic> s) =>
                  s['userId'] == null && s['locked'] != true,
            )
            .cast<Map<String, dynamic>?>()
            .firstWhere((_) => true, orElse: () => null);
        if (openSeat != null) {
          openSeat['userId'] = userId;
          openSeat['muted'] = false;
          openSeat['videoOn'] = room['mode'] == 'video';
          listeners.remove(userId);
        } else if (!listeners.contains(userId)) {
          listeners.add(userId);
        }
      } else if (!listeners.contains(userId)) {
        listeners.add(userId);
      }
    }
    return _serializeLiveRoom(room);
  }

  bool leaveLiveRoom(String roomId, String userId) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return false;
    bool changed = false;
    final List<Map<String, dynamic>> seats = (room['seats'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    for (final Map<String, dynamic> s in seats) {
      if (s['userId'] == userId) {
        s['userId'] = null;
        s['muted'] = false;
        s['videoOn'] = false;
        changed = true;
      }
    }
    final List<String> listeners = (room['listenerIds'] as List<dynamic>)
        .cast<String>();
    if (listeners.remove(userId)) changed = true;
    final List<String> hands = (room['handRaisedIds'] as List<dynamic>)
        .cast<String>();
    if (hands.remove(userId)) changed = true;

    final bool hasAnyMember =
        seats.any((Map<String, dynamic> s) => s['userId'] != null) ||
        listeners.isNotEmpty;
    if (!hasAnyMember) {
      _liveRooms.remove(room);
      return true;
    }

    if (room['hostId'] == userId) {
      String? nextHost;
      for (final Map<String, dynamic> s in seats) {
        if (s['userId'] != null) {
          nextHost = s['userId'] as String;
          break;
        }
      }
      nextHost ??= listeners.isNotEmpty ? listeners.first : null;
      if (nextHost != null) {
        room['hostId'] = nextHost;
        room['hostName'] = findUserById(nextHost)?['name'] ?? 'Host';
        room['bigScreenUserId'] = nextHost;
      }
    }
    return changed;
  }

  bool leaveAllLiveRooms(String userId) {
    bool changed = false;
    final List<String> ids = _liveRooms
        .map((Map<String, dynamic> r) => r['id'] as String)
        .toList();
    for (final String rid in ids) {
      if (leaveLiveRoom(rid, userId)) changed = true;
    }
    return changed;
  }

  Map<String, dynamic>? updateLiveRoomSeat({
    required String roomId,
    required String actorId,
    required int seatIndex,
    required String action,
    String? targetUserId,
  }) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    final List<String> blocked =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    room['blockedIds'] = blocked;
    if (blocked.contains(actorId)) return null;

    final List<Map<String, dynamic>> seats = (room['seats'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final List<String> mods =
        (room['moderatorIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    room['moderatorIds'] = mods;
    final bool isHost = room['hostId'] == actorId;
    final bool isMod = mods.contains(actorId);
    final List<String> listeners = (room['listenerIds'] as List<dynamic>)
        .cast<String>();
    final List<String> hands = (room['handRaisedIds'] as List<dynamic>)
        .cast<String>();

    if (action == 'make_mod' &&
        isHost &&
        targetUserId != null &&
        targetUserId != actorId) {
      if (!mods.contains(targetUserId)) mods.add(targetUserId);
      return _serializeLiveRoom(room);
    }

    if (action == 'remove_mod' && isHost && targetUserId != null) {
      mods.remove(targetUserId);
      return _serializeLiveRoom(room);
    }

    if (action == 'block' &&
        (isHost || isMod) &&
        targetUserId != null &&
        targetUserId != actorId &&
        targetUserId != room['hostId']) {
      for (final Map<String, dynamic> s in seats) {
        if (s['userId'] == targetUserId) {
          s['userId'] = null;
          s['muted'] = false;
          s['videoOn'] = false;
        }
      }
      listeners.remove(targetUserId);
      hands.remove(targetUserId);
      mods.remove(targetUserId);
      if (!blocked.contains(targetUserId)) blocked.add(targetUserId);
      if (room['bigScreenUserId'] == targetUserId) {
        room['bigScreenUserId'] = room['hostId'];
      }
      return _serializeLiveRoom(room);
    }

    if (action == 'unblock' && (isHost || isMod) && targetUserId != null) {
      blocked.remove(targetUserId);
      return _serializeLiveRoom(room);
    }

    if (seatIndex < 0 || seatIndex >= seats.length) return null;
    final Map<String, dynamic> seat = seats[seatIndex];

    if (action == 'take') {
      if (!isHost) return null;
      if (seat['locked'] == true || seat['userId'] != null) return null;
      for (final Map<String, dynamic> s in seats) {
        if (s['userId'] == actorId) s['userId'] = null;
      }
      seat['userId'] = actorId;
      seat['muted'] = false;
      seat['hostMuted'] = false;
      seat['videoOn'] = room['mode'] == 'video';
      listeners.remove(actorId);
      hands.remove(actorId);
    } else if (action == 'leave') {
      if (seat['userId'] == actorId || isHost) {
        final String? removed = seat['userId'] as String?;
        seat['userId'] = null;
        seat['muted'] = false;
        seat['hostMuted'] = false;
        seat['videoOn'] = false;
        if (removed != null && !listeners.contains(removed)) {
          listeners.add(removed);
        }
        if (removed != null && room['bigScreenUserId'] == removed) {
          room['bigScreenUserId'] = room['hostId'];
        }
      }
    } else if (action == 'lock' && isHost) {
      seat['locked'] = true;
      final String? kicked = seat['userId'] as String?;
      if (kicked != null && kicked != actorId) {
        seat['userId'] = null;
        seat['muted'] = false;
        seat['hostMuted'] = false;
        seat['videoOn'] = false;
        if (!listeners.contains(kicked)) listeners.add(kicked);
        if (room['bigScreenUserId'] == kicked) {
          room['bigScreenUserId'] = room['hostId'];
        }
      }
    } else if (action == 'unlock' && isHost) {
      seat['locked'] = false;
    } else if (action == 'mute') {
      if (isHost) {
        seat['muted'] = true;
        if (seat['userId'] != actorId) {
          seat['hostMuted'] = true;
        }
      } else if (seat['userId'] == actorId) {
        seat['muted'] = true;
      }
    } else if (action == 'unmute') {
      if (isHost) {
        seat['muted'] = false;
        seat['hostMuted'] = false;
      } else if (seat['userId'] == actorId) {
        if (seat['hostMuted'] == true) return null;
        seat['muted'] = false;
      }
    } else if (action == 'video') {
      if (seat['userId'] == actorId) {
        seat['videoOn'] = !(seat['videoOn'] == true);
      }
    } else if (action == 'video_off' && isHost) {
      seat['videoOn'] = false;
    } else if (action == 'kick' && isHost) {
      final String? kicked = seat['userId'] as String? ?? targetUserId;
      if (kicked != null && kicked != actorId) {
        seat['userId'] = null;
        seat['muted'] = false;
        seat['hostMuted'] = false;
        seat['videoOn'] = false;
        if (!listeners.contains(kicked)) listeners.add(kicked);
        if (room['bigScreenUserId'] == kicked) {
          room['bigScreenUserId'] = room['hostId'];
        }
      }
    }
    return _serializeLiveRoom(room);
  }

  Map<String, dynamic>? updateLiveRoomHand({
    required String roomId,
    required String actorId,
    required String action,
    String? targetUserId,
  }) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    final List<String> blocked =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    if (blocked.contains(actorId)) return null;

    final List<String> hands = (room['handRaisedIds'] as List<dynamic>)
        .cast<String>();
    final List<String> listeners = (room['listenerIds'] as List<dynamic>)
        .cast<String>();
    final List<Map<String, dynamic>> seats = (room['seats'] as List<dynamic>)
        .cast<Map<String, dynamic>>();

    if (action == 'raise') {
      final bool alreadySeated = seats.any(
        (Map<String, dynamic> s) => s['userId'] == actorId,
      );
      if (!alreadySeated && !hands.contains(actorId)) {
        hands.add(actorId);
      }
    } else if (action == 'lower') {
      hands.remove(actorId);
    } else if ((action == 'approve' || action == 'invite') &&
        room['hostId'] == actorId &&
        targetUserId != null &&
        !blocked.contains(targetUserId)) {
      hands.remove(targetUserId);
      final bool alreadySeated = seats.any(
        (Map<String, dynamic> s) => s['userId'] == targetUserId,
      );
      if (!alreadySeated) {
        final Map<String, dynamic>? openSeat = seats
            .where(
              (Map<String, dynamic> s) =>
                  s['userId'] == null && s['locked'] != true,
            )
            .cast<Map<String, dynamic>?>()
            .firstWhere((_) => true, orElse: () => null);
        if (openSeat != null) {
          openSeat['userId'] = targetUserId;
          openSeat['muted'] = false;
          openSeat['videoOn'] = room['mode'] == 'video';
          listeners.remove(targetUserId);
        } else if (seats.length < 11) {
          seats.add(<String, dynamic>{
            'index': seats.length,
            'userId': targetUserId,
            'muted': false,
            'videoOn': room['mode'] == 'video',
            'locked': false,
          });
          listeners.remove(targetUserId);
        }
      }
    } else if (action == 'decline' &&
        room['hostId'] == actorId &&
        targetUserId != null) {
      hands.remove(targetUserId);
    }
    return _serializeLiveRoom(room);
  }

  Map<String, dynamic>? updateLiveRoomMode({
    required String roomId,
    required String actorId,
    String? title,
    String? mode,
    String? layout,
    String? bigScreenUserId,
    bool? pkActive,
    String? pkRightName,
    bool pkReset = false,
    List<dynamic>? goals,
  }) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    if (room['hostId'] != actorId) return _serializeLiveRoom(room);

    if (title != null && title.trim().isNotEmpty) {
      room['title'] = title.trim();
    }
    if (mode == 'voice' || mode == 'video') {
      room['mode'] = mode;
      final List<dynamic> seats = room['seats'] as List<dynamic>;
      for (int i = 0; i < seats.length; i++) {
        final Map<String, dynamic> s = seats[i] as Map<String, dynamic>;
        if (mode == 'voice') {
          s['videoOn'] = false;
        } else if (i == 0 && s['userId'] != null) {
          s['videoOn'] = true;
        }
      }
    }
    if (layout != null &&
        <String>{
          'stage',
          'nine_seat',
          'thirteen_round',
          'big_screen',
          'pk',
          'fluid_panel',
          'fluid_grid',
          'side_by_side',
          'spotlight',
          'roundtable_1',
          'roundtable_2',
        }.contains(layout)) {
      room['layout'] = layout;
      final Map<String, dynamic> pk = room['pk'] as Map<String, dynamic>;
      if (layout == 'pk') {
        pk['active'] = true;
        if ((pk['endsAtMs'] as int? ?? 0) <=
            DateTime.now().millisecondsSinceEpoch) {
          pk['endsAtMs'] = DateTime.now()
              .add(const Duration(minutes: 3))
              .millisecondsSinceEpoch;
        }
      } else {
        pk['active'] = false;
      }
    }
    if (bigScreenUserId != null && bigScreenUserId.isNotEmpty) {
      room['bigScreenUserId'] = bigScreenUserId;
    }
    final Map<String, dynamic> pk = room['pk'] as Map<String, dynamic>;
    if (pkActive != null) {
      pk['active'] = pkActive;
      if (pkActive) {
        pk['endsAtMs'] = DateTime.now()
            .add(const Duration(minutes: 3))
            .millisecondsSinceEpoch;
      }
    }
    if (pkRightName != null && pkRightName.trim().isNotEmpty) {
      pk['rightName'] = pkRightName.trim();
    }
    if (pkReset) {
      pk['leftScore'] = 0;
      pk['rightScore'] = 0;
      pk['endsAtMs'] = DateTime.now()
          .add(const Duration(minutes: 3))
          .millisecondsSinceEpoch;
    }
    if (goals != null) {
      final List<Map<String, dynamic>> nextGoals = <Map<String, dynamic>>[];
      for (final dynamic g in goals) {
        if (g is Map<String, dynamic>) {
          final String gName = (g['giftName'] as String? ?? '').trim();
          final String gEmoji = (g['emoji'] as String? ?? '🌹').trim();
          final int target = ((g['target'] as num?)?.toInt() ?? 10).clamp(
            1,
            9999,
          );
          final int current = ((g['current'] as num?)?.toInt() ?? 0).clamp(
            0,
            9999,
          );
          if (gName.isNotEmpty) {
            nextGoals.add(<String, dynamic>{
              'giftName': gName,
              'emoji': gEmoji,
              'target': target,
              'current': current,
            });
          }
        }
      }
      room['goals'] = nextGoals;
    }
    return _serializeLiveRoom(room);
  }

  Map<String, dynamic>? addLiveRoomMessage({
    required String roomId,
    required String userId,
    required String text,
  }) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    final List<String> blocked =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    if (blocked.contains(userId)) return null;
    final Map<String, dynamic>? user = findUserById(userId);
    final Map<String, dynamic> msg = <String, dynamic>{
      'id': 'lm_${DateTime.now().microsecondsSinceEpoch}',
      'senderId': userId,
      'senderName': user?['name'] ?? 'Guest',
      'text': text,
      'createdAt': DateTime.now().toIso8601String(),
    };
    final List<Map<String, dynamic>> msgs = (room['messages'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    msgs.add(msg);
    if (msgs.length > 50) {
      msgs.removeRange(0, msgs.length - 50);
    }
    return msg;
  }

  final List<Map<String, dynamic>> _walletRequests = <Map<String, dynamic>>[];

  Map<String, dynamic> createWalletRechargeRequest({
    required String userId,
    required String userName,
    required String userHandle,
    required int coins,
    required int bonus,
    required String currency,
    required String localPrice,
    required String paymentMethod,
    required String reference,
  }) {
    final Map<String, dynamic> item = <String, dynamic>{
      'id': 'wr_${DateTime.now().microsecondsSinceEpoch}',
      'userId': userId,
      'userName': userName,
      'userHandle': userHandle,
      'coins': coins,
      'bonus': bonus,
      'currency': currency,
      'localPrice': localPrice,
      'paymentMethod': paymentMethod,
      'reference': reference,
      'status': 'pending',
      'createdAt': DateTime.now().toIso8601String(),
    };
    _walletRequests.insert(0, item);
    if (_walletRequests.length > 200) {
      _walletRequests.removeRange(200, _walletRequests.length);
    }
    return Map<String, dynamic>.from(item);
  }

  List<Map<String, dynamic>> getWalletRequestsFor(
    String userId, {
    bool isAdmin = false,
  }) {
    if (isAdmin) {
      return _walletRequests
          .map((Map<String, dynamic> e) => Map<String, dynamic>.from(e))
          .toList();
    }
    return _walletRequests
        .where((Map<String, dynamic> e) => e['userId'] == userId)
        .map((Map<String, dynamic> e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Map<String, dynamic>? approveWalletRechargeRequest(String reqId) {
    for (final Map<String, dynamic> r in _walletRequests) {
      if (r['id'] == reqId && r['status'] == 'pending') {
        final String userId = r['userId'] as String? ?? '';
        final int totalCoins =
            ((r['coins'] as num?)?.toInt() ?? 0) +
            ((r['bonus'] as num?)?.toInt() ?? 0);
        final Map<String, dynamic>? user = topUpUserCoins(userId, totalCoins);
        if (user == null) return null;
        r['status'] = 'approved';
        r['resolvedAt'] = DateTime.now().toIso8601String();
        return <String, dynamic>{
          'request': Map<String, dynamic>.from(r),
          'user': user,
        };
      }
    }
    return null;
  }

  Map<String, dynamic>? rejectWalletRechargeRequest(String reqId) {
    for (final Map<String, dynamic> r in _walletRequests) {
      if (r['id'] == reqId && r['status'] == 'pending') {
        r['status'] = 'rejected';
        r['resolvedAt'] = DateTime.now().toIso8601String();
        return Map<String, dynamic>.from(r);
      }
    }
    return null;
  }

  final List<Map<String, dynamic>> _liveVideos = <Map<String, dynamic>>[];

  Map<String, dynamic>? verifyLiveProfileOtp(
    String userId, {
    required String email,
    required String phone,
    required String region,
  }) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    user['liveIdVerified'] = true;
    user['liveRegion'] = region.isEmpty ? 'Qatar' : region;
    if (email.isNotEmpty) user['email'] = email;
    if (phone.isNotEmpty) user['phone'] = phone;
    _persistUsers();
    return user;
  }

  Map<String, dynamic>? updateLiveProfile(
    String userId, {
    String? name,
    String? liveUsername,
    String? email,
    String? phone,
    String? region,
    String? bio,
    String? avatarUrl,
    String? password,
  }) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    if (name != null && name.trim().isNotEmpty) {
      user['liveDisplayName'] = name.trim();
    }
    if (liveUsername != null && liveUsername.trim().isNotEmpty) {
      String u = liveUsername.trim();
      if (!u.startsWith('@')) u = '@$u';
      user['liveUsername'] = u;
    }
    if (email != null && email.trim().isNotEmpty) {
      user['liveEmail'] = email.trim();
    }
    if (phone != null && phone.trim().isNotEmpty) {
      user['livePhone'] = phone.trim();
    }
    if (region != null && region.trim().isNotEmpty) {
      user['liveRegion'] = region.trim();
    }
    if (bio != null) {
      user['liveBio'] = bio.trim();
    }
    if (avatarUrl != null && avatarUrl.trim().isNotEmpty) {
      user['liveAvatarUrl'] = avatarUrl.trim();
    }
    if (password != null && password.trim().length >= 4) {
      user['livePassword'] = password.trim();
    }
    user['liveIdVerified'] = true;
    user['liveProfileReady'] = true;
    _persistUsers();
    return user;
  }

  Map<String, dynamic> _serializeLiveVideo(
    Map<String, dynamic> v,
    String viewerId,
  ) {
    final String uid = v['userId'] as String? ?? '';
    final Map<String, dynamic>? author = findUserById(uid);
    final List<String> likedBy = (v['likedBy'] as List<dynamic>? ?? <dynamic>[])
        .cast<String>();
    final String liveName = (author?['liveDisplayName'] as String? ?? '')
        .trim();
    final String liveHandle = (author?['liveUsername'] as String? ?? '').trim();
    final String liveAvatar = (author?['liveAvatarUrl'] as String? ?? '')
        .trim();
    return <String, dynamic>{
      'id': v['id'],
      'userId': uid,
      'userName': liveName.isNotEmpty
          ? liveName
          : (author?['name'] ?? v['userName'] ?? 'Creator'),
      'userHandle': liveHandle.isNotEmpty
          ? liveHandle
          : (author?['handle'] ?? '@creator'),
      'userAvatarUrl': liveAvatar.isNotEmpty
          ? liveAvatar
          : (author?['avatarUrl'] ?? ''),
      'title': v['title'] ?? 'Calyx Short',
      'videoUrl': v['videoUrl'] ?? '',
      'likesCount': likedBy.length,
      'viewsCount': (v['viewsCount'] as num?)?.toInt() ?? 0,
      'likedByMe': likedBy.contains(viewerId),
      'createdAt': v['createdAt'] ?? '',
    };
  }

  List<Map<String, dynamic>> getLiveVideos(String viewerId) {
    return _liveVideos
        .map((Map<String, dynamic> v) => _serializeLiveVideo(v, viewerId))
        .toList();
  }

  Map<String, dynamic> createLiveVideo({
    required String userId,
    required String title,
    required String videoUrl,
  }) {
    final Map<String, dynamic>? author = findUserById(userId);
    final Map<String, dynamic> v = <String, dynamic>{
      'id': 'lv_${DateTime.now().microsecondsSinceEpoch}',
      'userId': userId,
      'userName': author?['name'] ?? 'Creator',
      'title': title,
      'videoUrl': videoUrl,
      'likedBy': <String>[],
      'viewsCount': 0,
      'createdAt': DateTime.now().toIso8601String(),
    };
    _liveVideos.insert(0, v);
    if (_liveVideos.length > 200) {
      _liveVideos.removeRange(200, _liveVideos.length);
    }
    return _serializeLiveVideo(v, userId);
  }

  Map<String, dynamic>? toggleLiveVideoLike(String videoId, String userId) {
    for (final Map<String, dynamic> v in _liveVideos) {
      if (v['id'] == videoId) {
        final List<String> likedBy = (v['likedBy'] as List<dynamic>)
            .cast<String>();
        if (likedBy.contains(userId)) {
          likedBy.remove(userId);
        } else {
          likedBy.add(userId);
        }
        return _serializeLiveVideo(v, userId);
      }
    }
    return null;
  }

  Map<String, dynamic>? recordLiveVideoView(String videoId, String userId) {
    for (final Map<String, dynamic> v in _liveVideos) {
      if (v['id'] == videoId) {
        v['viewsCount'] = ((v['viewsCount'] as num?)?.toInt() ?? 0) + 1;
        return _serializeLiveVideo(v, userId);
      }
    }
    return null;
  }

  Map<String, dynamic>? topUpUserCoins(String userId, int amount) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    final int current = (user['coins'] as num?)?.toInt() ?? 500;
    user['coins'] = current + amount;
    _persistUsers();
    return user;
  }

  Map<String, dynamic>? resetUserLevel(String userId) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    user['xp'] = 0;
    _persistUsers();
    return user;
  }

  Map<String, dynamic>? applyVerifiedBadge(
    String userId, {
    required String tier,
  }) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    user['isVerified'] = true;
    user['verifiedTier'] = tier.isEmpty ? 'creator' : tier;
    _persistUsers();
    return user;
  }

  Map<String, dynamic>? sendLiveRoomGift({
    required String roomId,
    required String senderId,
    required String giftName,
    required String emoji,
    required int points,
    required String side,
    String? recipientId,
    String? recipientName,
  }) {
    final Map<String, dynamic>? room = _findLiveRoom(roomId);
    if (room == null) return null;
    final List<String> blocked =
        (room['blockedIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    if (blocked.contains(senderId)) return null;
    final Map<String, dynamic>? sender = findUserById(senderId);
    Map<String, dynamic>? hostUser;
    final String hostId = room['hostId'] as String? ?? '';
    final String targetId = (recipientId != null && recipientId.isNotEmpty)
        ? recipientId
        : hostId;
    String resolvedRecipientName = (recipientName ?? '').trim();
    if (resolvedRecipientName.isEmpty) {
      if (targetId == hostId) {
        resolvedRecipientName = room['hostName'] as String? ?? 'Host';
      } else {
        final Map<String, dynamic>? target = findUserById(targetId);
        resolvedRecipientName = target?['name'] as String? ?? 'Guest';
      }
    }
    if (sender != null) {
      final int bal = (sender['coins'] as num?)?.toInt() ?? 500;
      if (bal < points) {
        return null;
      }
      sender['coins'] = bal - points;
      sender['xp'] = ((sender['xp'] as num?)?.toInt() ?? 0) + points;
      if (targetId.isNotEmpty && targetId != senderId) {
        final Map<String, dynamic>? target = findUserById(targetId);
        if (target != null) {
          final int targetBal = (target['coins'] as num?)?.toInt() ?? 500;
          target['coins'] = targetBal + ((points * 70) ~/ 100);
          target['xp'] = ((target['xp'] as num?)?.toInt() ?? 0) + points;
          hostUser = target;
        }
      }
      _persistUsers();
    }
    room['coinsEarned'] =
        ((room['coinsEarned'] as num?)?.toInt() ?? 0) + points;
    final List<dynamic> goals =
        (room['goals'] as List<dynamic>? ?? <dynamic>[]);
    for (final dynamic g in goals) {
      if (g is Map<String, dynamic> &&
          (g['giftName'] as String? ?? '').toLowerCase() ==
              giftName.toLowerCase()) {
        g['current'] = ((g['current'] as num?)?.toInt() ?? 0) + 1;
      }
    }
    final Map<String, dynamic> pk = room['pk'] as Map<String, dynamic>;
    if (pk['active'] == true) {
      if (side == 'right') {
        pk['rightScore'] = (pk['rightScore'] as int? ?? 0) + points;
      } else {
        pk['leftScore'] = (pk['leftScore'] as int? ?? 0) + points;
      }
    }
    final Map<String, dynamic> gift = <String, dynamic>{
      'id': 'lg_${DateTime.now().millisecondsSinceEpoch}',
      'senderId': senderId,
      'senderName': sender?['name'] ?? 'Guest',
      'recipientId': targetId,
      'recipientName': resolvedRecipientName,
      'giftName': giftName,
      'emoji': emoji,
      'points': points,
      'side': side,
    };
    addLiveRoomMessage(
      roomId: roomId,
      userId: senderId,
      text: resolvedRecipientName.isNotEmpty
          ? 'sent $emoji $giftName to $resolvedRecipientName (+$points)'
          : 'sent $emoji $giftName (+$points)',
    );
    return <String, dynamic>{
      'gift': gift,
      'room': _serializeLiveRoom(room),
      if (sender != null) 'user': _publicUser(sender),
      if (hostUser != null) 'hostUser': _publicUser(hostUser),
    };
  }

  void _load() {
    if (usersFile.existsSync()) {
      final dynamic decoded = jsonDecode(usersFile.readAsStringSync());
      if (decoded is List) {
        for (final dynamic item in decoded) {
          if (item is Map<String, dynamic>) {
            _users.add(item);
          }
        }
      }
    }
    if (sessionsFile.existsSync()) {
      final dynamic decoded = jsonDecode(sessionsFile.readAsStringSync());
      if (decoded is Map) {
        decoded.forEach((dynamic k, dynamic v) {
          if (k is String && v is String) {
            _sessions[k] = v;
          }
        });
      }
    }
    if (conversationsFile.existsSync()) {
      final dynamic decoded = jsonDecode(conversationsFile.readAsStringSync());
      if (decoded is List) {
        for (final dynamic item in decoded) {
          if (item is Map<String, dynamic>) {
            _conversations.add(item);
          }
        }
      }
    }
    if (channelsFile.existsSync()) {
      final dynamic decoded = jsonDecode(channelsFile.readAsStringSync());
      const Set<String> dummyIds = <String>{
        'ch_general',
        'ch_botany',
        'ch_announcements',
      };
      bool stripped = false;
      if (decoded is List) {
        for (final dynamic item in decoded) {
          if (item is Map<String, dynamic>) {
            if (dummyIds.contains(item['id'])) {
              stripped = true;
              continue;
            }
            _channels.add(item);
          }
        }
      }
      if (stripped) {
        _persistChannels();
      }
    }
  }

  Future<void> loadFromCloud() async {
    final _FirestoreSync cloud = _FirestoreSync.instance;
    if (!cloud.enabled) {
      return;
    }

    final dynamic usersData = await cloud.loadDoc('users');
    if (usersData is List) {
      _users
        ..clear()
        ..addAll(usersData.whereType<Map<String, dynamic>>());
      usersFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(_users),
      );
    }

    final dynamic sessionsData = await cloud.loadDoc('sessions');
    if (sessionsData is Map) {
      _sessions.clear();
      sessionsData.forEach((dynamic k, dynamic v) {
        if (k is String && v is String) {
          _sessions[k] = v;
        }
      });
      sessionsFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(_sessions),
      );
    }

    final dynamic convData = await cloud.loadDoc('conversations');
    if (convData is List) {
      _conversations
        ..clear()
        ..addAll(convData.whereType<Map<String, dynamic>>());
      conversationsFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(_conversations),
      );
    }

    final dynamic channelsData = await cloud.loadDoc('channels');
    if (channelsData is List) {
      const Set<String> dummyIds = <String>{
        'ch_general',
        'ch_botany',
        'ch_announcements',
      };
      _channels.clear();
      for (final dynamic item in channelsData) {
        if (item is Map<String, dynamic> && !dummyIds.contains(item['id'])) {
          _channels.add(item);
        }
      }
      channelsFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(_channels),
      );
    }
  }

  void _persistUsers() {
    final String jsonStr = const JsonEncoder.withIndent('  ').convert(_users);
    usersFile.writeAsStringSync(jsonStr);
    _FirestoreSync.instance.saveDoc('users', jsonStr);
  }

  void _persistSessions() {
    final String jsonStr = const JsonEncoder.withIndent('  ')
        .convert(_sessions);
    sessionsFile.writeAsStringSync(jsonStr);
    _FirestoreSync.instance.saveDoc('sessions', jsonStr);
  }

  void _persistConversations() {
    final String jsonStr = const JsonEncoder.withIndent('  ')
        .convert(_conversations);
    conversationsFile.writeAsStringSync(jsonStr);
    _FirestoreSync.instance.saveDoc('conversations', jsonStr);
  }

  void _persistChannels() {
    final String jsonStr = const JsonEncoder.withIndent('  ')
        .convert(_channels);
    channelsFile.writeAsStringSync(jsonStr);
    _FirestoreSync.instance.saveDoc('channels', jsonStr);
  }

  List<Map<String, dynamic>> getChannels() => _channels;

  Map<String, dynamic>? findChannelById(String id) {
    for (final Map<String, dynamic> c in _channels) {
      if (c['id'] == id) return c;
    }
    return null;
  }

  Map<String, dynamic>? findChannelBySlug(String slug) {
    for (final Map<String, dynamic> c in _channels) {
      if (c['slug'] == slug) return c;
    }
    return null;
  }

  Map<String, dynamic> renameChannel({
    required String channelId,
    required String slug,
    required String subtitle,
  }) {
    final Map<String, dynamic> ch = findChannelById(channelId)!;
    ch['slug'] = slug;
    if (subtitle.isNotEmpty) {
      ch['subtitle'] = subtitle;
    }
    _persistChannels();
    return ch;
  }

  bool deleteChannel(String channelId) {
    final int idx = _channels.indexWhere(
      (Map<String, dynamic> ch) => ch['id'] == channelId,
    );
    if (idx == -1) return false;
    _channels.removeAt(idx);
    _persistChannels();
    return true;
  }

  final List<Map<String, dynamic>> _extraVoiceLounges =
      <Map<String, dynamic>>[];

  List<Map<String, dynamic>> get _allRawLounges =>
      <Map<String, dynamic>>[_voiceLounge, ..._extraVoiceLounges];

  Map<String, dynamic> _newRawLounge({
    required String id,
    required String title,
    required String creatorId,
    String category = 'Trending',
    String notice =
        'Welcome to CalyxChat Voice Lounge! Be respectful & have fun.',
  }) {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'category': category,
      'hostId': creatorId,
      'notice': notice,
      'seatCount': 8,
      'roomLevel': 1,
      'roomXp': 0,
      'themeId': 'emerald',
      'pinCode': '',
      'friendsOnly': false,
      'slowModeSeconds': 0,
      'blockedWords': <String>[],
      'adminIds': <String>[],
      'bannedIds': <String>[],
      'micQueueIds': <String>[],
      'participantIds': creatorId.isNotEmpty ? <String>[creatorId] : <String>[],
      'seats': List<Map<String, dynamic>>.generate(
        16,
        (int i) => <String, dynamic>{
          'index': i,
          'userId': (i == 0 && creatorId.isNotEmpty) ? creatorId : '',
          'isLocked': false,
          'isMuted': false,
          'isHost': i == 0,
          'diamondsReceived': 0,
          'timerEndsAtMs': 0,
        },
      ),
      'messages': <Map<String, dynamic>>[],
      'redPackets': <Map<String, dynamic>>[],
      'treasureProgress': 0,
      'bgmTitle': 'Chill Lo-fi',
      'bgmPlaying': false,
      'bgmVolume': 0.4,
      'voiceEffect': 'Natural',
      'pk': null,
      'scheduledEvents': <Map<String, dynamic>>[],
      'fanClubMembers': <String>[],
      'cpPairs': <String, String>{},
      'familyName': 'Calyx Royals',
      'familyPoints': 1250,
    };
  }

  Map<String, dynamic> _hydrateRawLounge(Map<String, dynamic> raw) {
    final List<String> ids =
        (raw['participantIds'] as List<dynamic>? ?? <dynamic>[]).cast<String>();
    final List<Map<String, dynamic>> participants = <Map<String, dynamic>>[];
    for (final String uid in ids) {
      final Map<String, dynamic>? u = findUserById(uid);
      if (u != null) participants.add(_publicUser(u));
    }
    final List<dynamic> rawSeats =
        raw['seats'] as List<dynamic>? ?? <dynamic>[];
    final List<Map<String, dynamic>> hydratedSeats = <Map<String, dynamic>>[];
    for (final dynamic item in rawSeats) {
      if (item is! Map) continue;
      final Map<String, dynamic> s = Map<String, dynamic>.from(item);
      final String uid = s['userId'] as String? ?? '';
      final Map<String, dynamic>? u = uid.isNotEmpty ? findUserById(uid) : null;
      hydratedSeats.add(<String, dynamic>{
        ...s,
        'user': u != null ? _publicUser(u) : null,
      });
    }
    final String hostId = raw['hostId'] as String? ?? '';
    final Map<String, dynamic>? hostUser =
        hostId.isNotEmpty ? findUserById(hostId) : null;
    return <String, dynamic>{
      ...raw,
      'category': raw['category'] ?? 'Trending',
      'hostName': hostUser?['name'] ?? 'Host',
      'participants': participants,
      'seats': hydratedSeats,
    };
  }

  List<Map<String, dynamic>> getVoiceLounges() {
    return _allRawLounges.map(_hydrateRawLounge).toList();
  }

  Map<String, dynamic> createVoiceLoungeRoom({
    required String creatorId,
    required String title,
    String category = 'Trending',
    String notice = '',
  }) {
    final Map<String, dynamic> raw = _newRawLounge(
      id: 'lounge_${_randomHex(5)}',
      title: title,
      creatorId: creatorId,
      category: category.isNotEmpty ? category : 'Trending',
      notice: notice.isNotEmpty
          ? notice
          : 'Welcome to $title! Be respectful & have fun.',
    );
    _extraVoiceLounges.insert(0, raw);
    return _hydrateRawLounge(raw);
  }

  Map<String, dynamic>? updateVoiceLoungeRoom({
    required String roomId,
    String? title,
    String? category,
    String? notice,
  }) {
    for (final Map<String, dynamic> r in _allRawLounges) {
      if (r['id'] == roomId) {
        if (title != null && title.trim().isNotEmpty) {
          r['title'] = title.trim();
        }
        if (category != null && category.trim().isNotEmpty) {
          r['category'] = category.trim();
        }
        if (notice != null) {
          r['notice'] = notice.trim();
        }
        return _hydrateRawLounge(r);
      }
    }
    return null;
  }

  bool deleteVoiceLoungeRoom(String roomId) {
    if (roomId == _voiceLounge['id']) return false;
    final int idx = _extraVoiceLounges.indexWhere(
      (Map<String, dynamic> r) => r['id'] == roomId,
    );
    if (idx == -1) return false;
    _extraVoiceLounges.removeAt(idx);
    return true;
  }

  Map<String, dynamic>? operateVoiceLoungeRoom({
    required String roomId,
    required String userId,
    required String op,
    required Map<String, dynamic> body,
  }) {
    if (roomId == _voiceLounge['id']) {
      if (op == 'join') return joinVoiceLounge(userId);
      if (op == 'leave') {
        leaveVoiceLounge(userId);
        return getVoiceLounge();
      }
      return applyVoiceLoungeAction(userId, body);
    }
    final int idx = _extraVoiceLounges.indexWhere(
      (Map<String, dynamic> r) => r['id'] == roomId,
    );
    if (idx == -1) return null;
    final Map<String, dynamic> room = _extraVoiceLounges[idx];
    final List<String> ids = (room['participantIds'] as List<dynamic>)
        .cast<String>();
    final List<dynamic> seats = room['seats'] as List<dynamic>;
    if (op == 'join') {
      if (!ids.contains(userId)) ids.add(userId);
      return _hydrateRawLounge(room);
    }
    if (op == 'leave') {
      ids.remove(userId);
      for (final dynamic s in seats) {
        if (s is Map<String, dynamic> && s['userId'] == userId) {
          s['userId'] = '';
          s['isMuted'] = false;
        }
      }
      return _hydrateRawLounge(room);
    }
    // Reuse action logic on this room map by temporarily applying common ops
    final String action = (body['action'] as String? ?? '').trim();
    if (action == 'set_seat_count') {
      room['seatCount'] = ((body['seatCount'] as num?)?.toInt() ?? 8).clamp(8, 16);
    } else if (action == 'take_seat') {
      final int sIdx = (body['seatIndex'] as num?)?.toInt() ?? 0;
      if (sIdx >= 0 && sIdx < seats.length) {
        final Map<String, dynamic> seat = seats[sIdx] as Map<String, dynamic>;
        if (seat['isLocked'] != true && (seat['userId'] as String? ?? '').isEmpty) {
          for (final dynamic s in seats) {
            if (s is Map<String, dynamic> && s['userId'] == userId) s['userId'] = '';
          }
          seat['userId'] = userId;
        }
      }
    } else if (action == 'leave_seat') {
      for (final dynamic s in seats) {
        if (s is Map<String, dynamic> && s['userId'] == userId) s['userId'] = '';
      }
    } else if (action == 'send_chat') {
      final String text = (body['text'] as String? ?? '').trim();
      if (text.isNotEmpty) {
        final Map<String, dynamic>? actor = findUserById(userId);
        (room['messages'] as List<dynamic>).add(<String, dynamic>{
          'id': 'vl_${DateTime.now().microsecondsSinceEpoch}',
          'senderId': userId,
          'senderName': actor?['name'] ?? 'User',
          'text': text,
          'timestamp': DateTime.now().toUtc().toIso8601String().substring(11, 16),
          'wealthLevel': (body['wealthLevel'] as num?)?.toInt() ?? 1,
          'svipLevel': (body['svipLevel'] as num?)?.toInt() ?? 0,
          'isSystem': false,
        });
      }
    } else if (action == 'set_theme') {
      room['themeId'] = body['themeId'] ?? 'emerald';
    } else if (action == 'set_notice') {
      room['notice'] = body['notice'] ?? '';
    }
    return _hydrateRawLounge(room);
  }

  final List<Map<String, dynamic>> _groups = <Map<String, dynamic>>[];

  List<Map<String, dynamic>> getGroupsForUser(String userId) {
    return _groups
        .where((Map<String, dynamic> g) {
          final bool isPub = g['isPublic'] == true;
          final List<String> members =
              (g['memberIds'] as List<dynamic>).cast<String>();
          return isPub || members.contains(userId);
        })
        .map((Map<String, dynamic> g) => Map<String, dynamic>.from(g))
        .toList();
  }

  List<Map<String, dynamic>> getAllPublicGroups() {
    return _groups
        .where((Map<String, dynamic> g) => g['isPublic'] == true)
        .toList();
  }

  Map<String, dynamic> createGroup({
    required String creatorId,
    required String name,
    required String description,
    required bool isPublic,
    required List<String> memberIds,
  }) {
    final List<String> allMembers = <String>{creatorId, ...memberIds}.toList();
    final Map<String, dynamic> grp = <String, dynamic>{
      'id': 'grp_${_randomHex(6)}',
      'name': name,
      'description': description,
      'isPublic': isPublic,
      'creatorId': creatorId,
      'memberIds': allMembers,
      'memberCount': allMembers.length,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
    _groups.insert(0, grp);
    return grp;
  }

  Map<String, dynamic>? updateGroup({
    required String groupId,
    String? name,
    String? description,
    bool? isPublic,
  }) {
    for (final Map<String, dynamic> g in _groups) {
      if (g['id'] == groupId) {
        if (name != null && name.trim().isNotEmpty) g['name'] = name.trim();
        if (description != null) g['description'] = description.trim();
        if (isPublic != null) g['isPublic'] = isPublic;
        return g;
      }
    }
    return null;
  }

  bool deleteGroup(String groupId) {
    final int idx = _groups.indexWhere(
      (Map<String, dynamic> g) => g['id'] == groupId,
    );
    if (idx == -1) return false;
    _groups.removeAt(idx);
    return true;
  }

  Map<String, dynamic>? joinPublicGroup(String groupId, String userId) {
    for (final Map<String, dynamic> g in _groups) {
      if (g['id'] == groupId) {
        final List<String> members =
            (g['memberIds'] as List<dynamic>).cast<String>();
        if (!members.contains(userId)) members.add(userId);
        g['memberCount'] = members.length;
        return g;
      }
    }
    return null;
  }

  Map<String, dynamic>? leaveGroup(String groupId, String userId) {
    for (final Map<String, dynamic> g in _groups) {
      if (g['id'] == groupId) {
        final List<String> members =
            (g['memberIds'] as List<dynamic>).cast<String>();
        members.remove(userId);
        g['memberCount'] = members.length;
        return g;
      }
    }
    return null;
  }

  Map<String, dynamic> createChannel({
    required String slug,
    required String subtitle,
    required String creatorName,
  }) {
    final String id = 'ch_${_randomHex(6)}';
    final Map<String, dynamic> ch = <String, dynamic>{
      'id': id,
      'slug': slug,
      'subtitle': subtitle,
      'memberCountLabel': '1',
      'lastSender': creatorName,
      'lastMessage': 'Created #$slug',
      'isAnnouncement': false,
      'messages': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'chm_${_randomHex(6)}',
          'channelId': id,
          'senderId': 'system',
          'senderName': creatorName,
          'text': 'Created #$slug ($subtitle)',
          'timestamp': _localTimestamp(),
          'createdAt': DateTime.now().toUtc().toIso8601String(),
        },
      ],
    };
    _channels.insert(0, ch);
    _persistChannels();
    return ch;
  }

  Map<String, dynamic> appendChannelMessage({
    required String channelId,
    required String senderId,
    required String senderName,
    required String text,
  }) {
    final Map<String, dynamic> ch = findChannelById(channelId)!;
    final Map<String, dynamic> msg = <String, dynamic>{
      'id': 'chm_${_randomHex(8)}',
      'channelId': channelId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'timestamp': _localTimestamp(),
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
    final List<dynamic> msgs = ch['messages'] as List<dynamic>;
    msgs.add(msg);
    ch['lastSender'] = senderName;
    ch['lastMessage'] = text;
    _persistChannels();
    return msg;
  }

  String _localTimestamp() {
    final DateTime localNow = DateTime.now();
    final int hour12 = localNow.hour == 0
        ? 12
        : (localNow.hour > 12 ? localNow.hour - 12 : localNow.hour);
    final String amPm = localNow.hour >= 12 ? 'PM' : 'AM';
    final String minute = localNow.minute.toString().padLeft(2, '0');
    return '$hour12:$minute $amPm';
  }

  Map<String, dynamic>? findUserByEmail(String email) {
    for (final Map<String, dynamic> u in _users) {
      if (u['email'] == email) return u;
    }
    return null;
  }

  Map<String, dynamic>? findUserByPhone(String phone) {
    final String target = _normalizePhone(phone);
    if (target.isEmpty) return null;
    for (final Map<String, dynamic> u in _users) {
      final String existing = _normalizePhone(u['phone'] as String? ?? '');
      if (existing.isNotEmpty && existing == target) return u;
    }
    return null;
  }

  Map<String, dynamic>? findUserByCnic(String cnic) {
    final String target = _normalizeCnic(cnic);
    if (target.isEmpty) return null;
    for (final Map<String, dynamic> u in _users) {
      final String existing = _normalizeCnic(u['cnic'] as String? ?? '');
      if (existing.isNotEmpty && existing == target) return u;
    }
    return null;
  }

  Map<String, dynamic>? findUserById(String id) {
    for (final Map<String, dynamic> u in _users) {
      if (u['id'] == id) return u;
    }
    return null;
  }

  List<Map<String, dynamic>> searchUsers(
    String query, {
    required String excludeUserId,
  }) {
    return _users.where((Map<String, dynamic> u) {
      if (u['id'] == excludeUserId) return false;
      if (query.isEmpty) return true;
      final String name = (u['name'] as String? ?? '').toLowerCase();
      final String email = (u['email'] as String? ?? '').toLowerCase();
      final String handle = (u['handle'] as String? ?? '').toLowerCase();
      return name.contains(query) ||
          email.contains(query) ||
          handle.contains(query);
    }).toList();
  }

  void saveUser(Map<String, dynamic> user) {
    _users.add(user);
    _persistUsers();
  }

  bool deleteUser(String userId) {
    final int before = _users.length;
    _users.removeWhere((Map<String, dynamic> u) => u['id'] == userId);
    if (_users.length == before) return false;
    _sessions.removeWhere((String _, String uid) => uid == userId);
    _persistUsers();
    _persistSessions();
    return true;
  }

  String createSession(String userId) {
    final String token = _randomHex(32);
    _sessions[token] = userId;
    _persistSessions();
    return token;
  }

  Map<String, dynamic>? findUserByToken(String token) {
    final String? userId = _sessions[token];
    if (userId == null) return null;
    return findUserById(userId);
  }

  void deleteSession(String token) {
    if (_sessions.remove(token) != null) {
      _persistSessions();
    }
  }

  String _dmIdFor(String a, String b) {
    final List<String> pair = <String>[a, b]..sort();
    return 'dm_${pair[0]}_${pair[1]}';
  }

  Map<String, dynamic>? findConversationById(String convId) {
    for (final Map<String, dynamic> c in _conversations) {
      if (c['id'] == convId) return c;
    }
    return null;
  }

  Map<String, dynamic> getOrCreateDm(String userA, String userB) {
    final String convId = _dmIdFor(userA, userB);
    final Map<String, dynamic>? existing = findConversationById(convId);
    if (existing != null) return existing;

    final List<String> sorted = <String>[userA, userB]..sort();
    final Map<String, dynamic> created = <String, dynamic>{
      'id': convId,
      'participants': sorted,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'messages': <Map<String, dynamic>>[],
    };
    _conversations.insert(0, created);
    _persistConversations();
    return created;
  }

  Map<String, dynamic> appendMessage({
    required String convId,
    required String senderId,
    required String senderName,
    required String text,
    String type = 'text',
    String? fileName,
    String? fileSize,
    String? fileUrl,
    String? mimeType,
    String? voiceDuration,
    bool isViewOnce = false,
    Map<String, dynamic>? meta,
  }) {
    final Map<String, dynamic> conv = findConversationById(convId)!;
    final DateTime now = DateTime.now().toUtc();
    final DateTime localNow = DateTime.now();
    final int hour12 = localNow.hour == 0
        ? 12
        : (localNow.hour > 12 ? localNow.hour - 12 : localNow.hour);
    final String amPm = localNow.hour >= 12 ? 'PM' : 'AM';
    final String minute = localNow.minute.toString().padLeft(2, '0');

    final Map<String, dynamic> msg = <String, dynamic>{
      'id': 'msg_${_randomHex(8)}',
      'conversationId': convId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'type': type,
      if (fileName != null) 'fileName': fileName,
      if (fileSize != null) 'fileSize': fileSize,
      if (fileUrl != null) 'fileUrl': fileUrl,
      if (mimeType != null) 'mimeType': mimeType,
      if (voiceDuration != null) 'voiceDuration': voiceDuration,
      if (isViewOnce) 'isViewOnce': true,
      if (meta != null) 'meta': meta,
      'timestamp': '$hour12:$minute $amPm',
      'createdAt': now.toIso8601String(),
    };

    final List<dynamic> msgs = conv['messages'] as List<dynamic>;
    msgs.add(msg);
    conv['updatedAt'] = now.toIso8601String();
    _conversations.remove(conv);
    _conversations.insert(0, conv);
    _persistConversations();
    return msg;
  }

  List<Map<String, dynamic>> getConversationsForUser(String userId) {
    final List<Map<String, dynamic>> mine = _conversations.where((c) {
      final List<dynamic> p = c['participants'] as List<dynamic>;
      return p.contains(userId);
    }).toList();
    return mine.map((c) => formatConversationForUser(c, userId)).toList();
  }

  Map<String, dynamic> formatConversationForUser(
    Map<String, dynamic> conv,
    String forUserId,
  ) {
    final List<String> participants = (conv['participants'] as List<dynamic>)
        .cast<String>();
    final String peerId = participants.firstWhere(
      (String id) => id != forUserId,
      orElse: () => forUserId,
    );
    final Map<String, dynamic>? peer = findUserById(peerId);
    return <String, dynamic>{
      'id': conv['id'],
      'updatedAt': conv['updatedAt'],
      'peer': peer == null
          ? <String, dynamic>{
              'id': peerId,
              'name': 'Calyx User',
              'email': '',
              'handle': '@calyx.user',
              'createdAt': '',
            }
          : _publicUser(peer),
      'messages': conv['messages'],
    };
  }

  Map<String, dynamic>? updateUserProfile({
    required String userId,
    String? name,
    String? handle,
    String? bio,
    String? avatarUrl,
  }) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    if (name != null) user['name'] = name;
    if (handle != null) user['handle'] = handle;
    if (bio != null) user['bio'] = bio;
    if (avatarUrl != null) user['avatarUrl'] = avatarUrl;
    _persistUsers();
    return user;
  }

  Map<String, dynamic>? updateTwoStepPin({
    required String userId,
    required bool enabled,
    required String pinHash,
  }) {
    final Map<String, dynamic>? user = findUserById(userId);
    if (user == null) return null;
    user['twoStepEnabled'] = enabled;
    user['twoStepPinHash'] = pinHash;
    _persistUsers();
    return user;
  }

  void clearConversationMessages(String convId) {
    final Map<String, dynamic>? conv = findConversationById(convId);
    if (conv == null) return;
    final List<dynamic> msgs = conv['messages'] as List<dynamic>;
    msgs.clear();
    conv['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    _persistConversations();
  }

  void deleteConversationMessage(String convId, String msgId) {
    final Map<String, dynamic>? conv = findConversationById(convId);
    if (conv == null) return;
    final List<dynamic> msgs = conv['messages'] as List<dynamic>;
    msgs.removeWhere(
      (dynamic m) => m is Map<String, dynamic> && m['id'] == msgId,
    );
    conv['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    _persistConversations();
  }
}

/// Pure-Dart SHA-256 implementation (FIPS 180-4) so the server needs no packages.
List<int> _sha256Bytes(List<int> input) {
  const List<int> k = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  int rotr(int x, int n) =>
      ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  final int bitLen = input.length * 8;
  final int padLen = ((input.length + 9 + 63) ~/ 64) * 64;
  final Uint8List padded = Uint8List(padLen);
  padded.setRange(0, input.length, input);
  padded[input.length] = 0x80;
  final ByteData lenData = ByteData.sublistView(padded, padLen - 8, padLen);
  lenData.setUint64(0, bitLen, Endian.big);

  int h0 = 0x6a09e667;
  int h1 = 0xbb67ae85;
  int h2 = 0x3c6ef372;
  int h3 = 0xa54ff53a;
  int h4 = 0x510e527f;
  int h5 = 0x9b05688c;
  int h6 = 0x1f83d9ab;
  int h7 = 0x5be0cd19;

  final Uint32List w = Uint32List(64);
  final ByteData blockView = ByteData.sublistView(padded);

  for (int offset = 0; offset < padLen; offset += 64) {
    for (int i = 0; i < 16; i++) {
      w[i] = blockView.getUint32(offset + i * 4, Endian.big);
    }
    for (int i = 16; i < 64; i++) {
      final int s0 =
          rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final int s1 =
          rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }

    int a = h0;
    int b = h1;
    int c = h2;
    int d = h3;
    int e = h4;
    int f = h5;
    int g = h6;
    int h = h7;

    for (int i = 0; i < 64; i++) {
      final int s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final int ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final int temp1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final int s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final int maj = (a & b) ^ (a & c) ^ (b & c);
      final int temp2 = (s0 + maj) & 0xffffffff;

      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }

    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }

  final Uint8List out = Uint8List(32);
  final ByteData outView = ByteData.sublistView(out);
  outView.setUint32(0, h0, Endian.big);
  outView.setUint32(4, h1, Endian.big);
  outView.setUint32(8, h2, Endian.big);
  outView.setUint32(12, h3, Endian.big);
  outView.setUint32(16, h4, Endian.big);
  outView.setUint32(20, h5, Endian.big);
  outView.setUint32(24, h6, Endian.big);
  outView.setUint32(28, h7, Endian.big);
  return out;
}

class _FirestoreSync {
  _FirestoreSync._()
    : project = (Platform.environment['FIRESTORE_PROJECT'] ?? '').trim(),
      database = (Platform.environment['FIRESTORE_DB'] ?? '(default)').trim();

  static final _FirestoreSync instance = _FirestoreSync._();

  final String project;
  final String database;
  final HttpClient _client = HttpClient();
  final Map<String, Future<void>> _writeQueues = <String, Future<void>>{};

  String? _cachedToken;
  DateTime _tokenExpiry = DateTime.fromMillisecondsSinceEpoch(0);

  bool get enabled => project.isNotEmpty;

  String _docUrl(String docId) =>
      'https://firestore.googleapis.com/v1/projects/$project/databases/$database/documents/calyx_state/$docId';

  Future<String?> _getAccessToken() async {
    if (_cachedToken != null &&
        DateTime.now().isBefore(
          _tokenExpiry.subtract(const Duration(minutes: 2)),
        )) {
      return _cachedToken;
    }
    try {
      final Uri uri = Uri.parse(
        'http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token',
      );
      final HttpClientRequest req = await _client.getUrl(uri);
      req.headers.set('Metadata-Flavor', 'Google');
      final HttpClientResponse res = await req.close();
      final String body = await utf8.decodeStream(res);
      if (res.statusCode == 200) {
        final dynamic decoded = jsonDecode(body);
        if (decoded is Map && decoded['access_token'] is String) {
          _cachedToken = decoded['access_token'] as String;
          final int expiresIn =
              (decoded['expires_in'] as num?)?.toInt() ?? 3600;
          _tokenExpiry = DateTime.now().add(Duration(seconds: expiresIn));
          return _cachedToken;
        }
      } else {
        stderr.writeln(
          '[Firestore] Metadata token HTTP ${res.statusCode}: $body',
        );
      }
    } catch (e) {
      stderr.writeln('[Firestore] Metadata token error: $e');
    }
    return null;
  }

  Future<dynamic> loadDoc(String docId) async {
    if (!enabled) {
      return null;
    }
    final String? token = await _getAccessToken();
    if (token == null) {
      return null;
    }
    try {
      final HttpClientRequest req = await _client.getUrl(
        Uri.parse(_docUrl(docId)),
      );
      req.headers.set('Authorization', 'Bearer $token');
      final HttpClientResponse res = await req.close();
      final String body = await utf8.decodeStream(res);
      if (res.statusCode == 404) {
        return null;
      }
      if (res.statusCode != 200) {
        stderr.writeln('[Firestore] Load $docId HTTP ${res.statusCode}: $body');
        return null;
      }
      final dynamic decoded = jsonDecode(body);
      if (decoded is Map) {
        final dynamic fields = decoded['fields'];
        if (fields is Map && fields['json'] is Map) {
          final dynamic val = fields['json']['stringValue'];
          if (val is String && val.isNotEmpty) {
            return jsonDecode(val);
          }
        }
      }
    } catch (e) {
      stderr.writeln('[Firestore] Load $docId error: $e');
    }
    return null;
  }

  void saveDoc(String docId, String jsonPayload) {
    if (!enabled) {
      return;
    }
    final Future<void> prev = _writeQueues[docId] ?? Future<void>.value();
    _writeQueues[docId] = prev
        .then((_) => _writeDoc(docId, jsonPayload))
        .catchError((Object e) {
          stderr.writeln('[Firestore] Save $docId queue error: $e');
        });
  }

  Future<void> _writeDoc(String docId, String jsonPayload) async {
    final String? token = await _getAccessToken();
    if (token == null) {
      return;
    }
    try {
      final HttpClientRequest req = await _client.patchUrl(
        Uri.parse(_docUrl(docId)),
      );
      req.headers.set('Authorization', 'Bearer $token');
      req.headers.contentType = ContentType.json;
      req.write(
        jsonEncode(<String, dynamic>{
          'fields': <String, dynamic>{
            'json': <String, dynamic>{'stringValue': jsonPayload},
          },
        }),
      );
      final HttpClientResponse res = await req.close();
      final String body = await utf8.decodeStream(res);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        stderr.writeln('[Firestore] Save $docId HTTP ${res.statusCode}: $body');
      }
    } catch (e) {
      stderr.writeln('[Firestore] Save $docId error: $e');
    }
  }
}

String _uploadDocId(String fileName) {
  final String encoded = Uri.encodeComponent(fileName).replaceAll('%', '_');
  return 'upload_$encoded';
}

void _persistUploadToFirestore(
  String fileName,
  String mimeType,
  String dataBase64,
) {
  if (!_FirestoreSync.instance.enabled) return;
  final String baseDocId = _uploadDocId(fileName);
  const int chunkSize = 700000;
  if (dataBase64.length <= chunkSize) {
    _FirestoreSync.instance.saveDoc(
      baseDocId,
      jsonEncode(<String, dynamic>{
        'fileName': fileName,
        'mimeType': mimeType,
        'dataBase64': dataBase64,
      }),
    );
    return;
  }
  final int totalChunks = (dataBase64.length / chunkSize).ceil();
  for (int i = 0; i < totalChunks; i++) {
    final int start = i * chunkSize;
    final int end = (start + chunkSize < dataBase64.length)
        ? start + chunkSize
        : dataBase64.length;
    _FirestoreSync.instance.saveDoc(
      '${baseDocId}_$i',
      jsonEncode(<String, dynamic>{
        'dataBase64': dataBase64.substring(start, end),
      }),
    );
  }
  _FirestoreSync.instance.saveDoc(
    baseDocId,
    jsonEncode(<String, dynamic>{
      'fileName': fileName,
      'mimeType': mimeType,
      'chunks': totalChunks,
    }),
  );
}

Future<void> _restoreUploadFromFirestore(
  String fileName,
  File targetFile,
) async {
  if (!_FirestoreSync.instance.enabled) return;
  final String baseDocId = _uploadDocId(fileName);
  final dynamic doc = await _FirestoreSync.instance.loadDoc(baseDocId);
  if (doc is! Map) return;
  String? b64 = doc['dataBase64'] as String?;
  if (b64 == null) {
    final int? chunks = (doc['chunks'] as num?)?.toInt();
    if (chunks != null && chunks > 0 && chunks <= 20) {
      final StringBuffer buf = StringBuffer();
      for (int i = 0; i < chunks; i++) {
        final dynamic part = await _FirestoreSync.instance.loadDoc(
          '${baseDocId}_$i',
        );
        if (part is! Map || part['dataBase64'] is! String) {
          return;
        }
        buf.write(part['dataBase64'] as String);
      }
      b64 = buf.toString();
    }
  }
  if (b64 == null || b64.isEmpty) return;
  try {
    final List<int> bytes = base64Decode(b64);
    if (!targetFile.parent.existsSync()) {
      targetFile.parent.createSync(recursive: true);
    }
    targetFile.writeAsBytesSync(bytes);
  } catch (e) {
    stderr.writeln('[UploadRestore] Failed to decode $fileName: $e');
  }
}

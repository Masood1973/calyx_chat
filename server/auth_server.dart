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
  final int port =
      int.tryParse(Platform.environment['PORT'] ?? '') ?? 3001;
  final Directory dataDir = Directory('server/data');
  if (!dataDir.existsSync()) {
    dataDir.createSync(recursive: true);
  }

  final _AuthStorage storage = _AuthStorage(
    usersFile: File('${dataDir.path}/users.json'),
    sessionsFile: File('${dataDir.path}/sessions.json'),
  );

  HttpServer server;
  try {
    server = await HttpServer.bind(
      InternetAddress.anyIPv6,
      port,
      v6Only: false,
    );
  } catch (_) {
    server = await HttpServer.bind(
      InternetAddress.anyIPv4,
      port,
    );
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
      await _handleRequest(request, storage);
    } catch (e, st) {
      stderr.writeln('Unhandled error: $e\n$st');
      await _sendJson(
        request.response,
        HttpStatus.internalServerError,
        <String, dynamic>{'error': 'Internal server error'},
      );
    }
  }
}

void _setCorsHeaders(HttpResponse response) {
  response.headers
    ..set('Access-Control-Allow-Origin', '*')
    ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
    ..set(
      'Access-Control-Allow-Headers',
      'Origin, Content-Type, Accept, Authorization',
    );
}

Future<void> _handleRequest(HttpRequest request, _AuthStorage storage) async {
  final String path = request.uri.path;
  final String method = request.method.toUpperCase();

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
      await _sendJson(request.response, HttpStatus.badRequest, <String, dynamic>{
        'error': 'Invalid JSON body',
      });
      return;
    }

    final String name = (body['name'] as String? ?? '').trim();
    final String email = (body['email'] as String? ?? '').trim().toLowerCase();
    final String password = body['password'] as String? ?? '';

    if (name.length < 2) {
      await _sendJson(request.response, HttpStatus.badRequest, <String, dynamic>{
        'error': 'Name must be at least 2 characters',
      });
      return;
    }
    if (!_isValidEmail(email)) {
      await _sendJson(request.response, HttpStatus.badRequest, <String, dynamic>{
        'error': 'Please enter a valid email address',
      });
      return;
    }
    if (password.length < 6) {
      await _sendJson(request.response, HttpStatus.badRequest, <String, dynamic>{
        'error': 'Password must be at least 6 characters',
      });
      return;
    }

    if (storage.findUserByEmail(email) != null) {
      await _sendJson(request.response, HttpStatus.conflict, <String, dynamic>{
        'error': 'An account with this email already exists',
      });
      return;
    }

    final String salt = _randomHex(16);
    final String passwordHash = _hashPassword(password, salt);
    final String handleBase = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final String handle =
        '@${handleBase.isEmpty ? 'calyxuser' : handleBase}.${_randomHex(2)}';

    final Map<String, dynamic> user = <String, dynamic>{
      'id': 'usr_${_randomHex(8)}',
      'name': name,
      'email': email,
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

  if (method == 'POST' && path == '/api/auth/login') {
    final Map<String, dynamic>? body = await _readJsonBody(request);
    if (body == null) {
      await _sendJson(request.response, HttpStatus.badRequest, <String, dynamic>{
        'error': 'Invalid JSON body',
      });
      return;
    }

    final String email = (body['email'] as String? ?? '').trim().toLowerCase();
    final String password = body['password'] as String? ?? '';

    final Map<String, dynamic>? user = storage.findUserByEmail(email);
    if (user == null) {
      await _sendJson(
        request.response,
        HttpStatus.unauthorized,
        <String, dynamic>{'error': 'Invalid email or password'},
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
        <String, dynamic>{'error': 'Invalid email or password'},
      );
      return;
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

  await _sendJson(request.response, HttpStatus.notFound, <String, dynamic>{
    'error': 'Not found',
  });
}

Map<String, dynamic> _publicUser(Map<String, dynamic> user) {
  return <String, dynamic>{
    'id': user['id'],
    'name': user['name'],
    'email': user['email'],
    'handle': user['handle'],
    'createdAt': user['createdAt'],
  };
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

class _AuthStorage {
  _AuthStorage({required this.usersFile, required this.sessionsFile}) {
    _load();
  }

  final File usersFile;
  final File sessionsFile;

  final List<Map<String, dynamic>> _users = <Map<String, dynamic>>[];
  final Map<String, String> _sessions = <String, String>{};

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
  }

  void _persistUsers() {
    usersFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(_users),
    );
  }

  void _persistSessions() {
    sessionsFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(_sessions),
    );
  }

  Map<String, dynamic>? findUserByEmail(String email) {
    for (final Map<String, dynamic> u in _users) {
      if (u['email'] == email) return u;
    }
    return null;
  }

  Map<String, dynamic>? findUserById(String id) {
    for (final Map<String, dynamic> u in _users) {
      if (u['id'] == id) return u;
    }
    return null;
  }

  void saveUser(Map<String, dynamic> user) {
    _users.add(user);
    _persistUsers();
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
}

/// Pure-Dart SHA-256 implementation (FIPS 180-4) so the server needs no packages.
List<int> _sha256Bytes(List<int> input) {
  const List<int> k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  int rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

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
      final int s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final int s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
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

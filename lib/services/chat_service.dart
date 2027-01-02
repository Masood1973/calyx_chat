import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/calyx_models.dart';
import 'api_config.dart';

class ServerMessage {
  const ServerMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.createdAt,
    this.type = 'text',
    this.fileName,
    this.fileSize,
    this.fileUrl,
    this.mimeType,
    this.voiceDuration,
    this.isViewOnce = false,
    this.meta,
  });

  factory ServerMessage.fromJson(Map<String, dynamic> json) {
    return ServerMessage(
      id: json['id'] as String? ?? '',
      conversationId: json['conversationId'] as String? ?? '',
      senderId: json['senderId'] as String? ?? '',
      senderName: json['senderName'] as String? ?? '',
      text: json['text'] as String? ?? '',
      timestamp: json['timestamp'] as String? ?? 'Now',
      createdAt: json['createdAt'] as String? ?? '',
      type: json['type'] as String? ?? 'text',
      fileName: json['fileName'] as String?,
      fileSize: json['fileSize'] as String?,
      fileUrl: json['fileUrl'] as String?,
      mimeType: json['mimeType'] as String?,
      voiceDuration: json['voiceDuration'] as String?,
      isViewOnce: json['isViewOnce'] == true,
      meta: json['meta'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['meta'] as Map<String, dynamic>)
          : null,
    );
  }

  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String text;
  final String timestamp;
  final String createdAt;
  final String type;
  final String? fileName;
  final String? fileSize;
  final String? fileUrl;
  final String? mimeType;
  final String? voiceDuration;
  final bool isViewOnce;
  final Map<String, dynamic>? meta;
}

class UploadedFileResult {
  const UploadedFileResult({
    required this.url,
    required this.fileName,
    required this.fileSize,
    required this.mimeType,
    required this.kind,
  });

  final String url;
  final String fileName;
  final String fileSize;
  final String mimeType;
  final String kind;
}

class ServerConversation {
  const ServerConversation({
    required this.id,
    required this.peer,
    required this.messages,
    required this.updatedAt,
  });

  factory ServerConversation.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawMsgs =
        json['messages'] as List<dynamic>? ?? <dynamic>[];
    return ServerConversation(
      id: json['id'] as String? ?? '',
      peer: UserAccount.fromJson(
        json['peer'] as Map<String, dynamic>? ?? <String, dynamic>{},
      ),
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(ServerMessage.fromJson)
          .toList(),
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }

  final String id;
  final UserAccount peer;
  final List<ServerMessage> messages;
  final String updatedAt;
}

class ServerChannel {
  const ServerChannel({
    required this.id,
    required this.slug,
    required this.subtitle,
    required this.memberCountLabel,
    required this.lastSender,
    required this.lastMessage,
    required this.isAnnouncement,
    required this.messages,
  });

  factory ServerChannel.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawMsgs =
        json['messages'] as List<dynamic>? ?? <dynamic>[];
    return ServerChannel(
      id: json['id'] as String? ?? '',
      slug: json['slug'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      memberCountLabel: json['memberCountLabel'] as String? ?? '1',
      lastSender: json['lastSender'] as String? ?? '',
      lastMessage: json['lastMessage'] as String? ?? '',
      isAnnouncement: json['isAnnouncement'] as bool? ?? false,
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(ServerMessage.fromJson)
          .toList(),
    );
  }

  final String id;
  final String slug;
  final String subtitle;
  final String memberCountLabel;
  final String lastSender;
  final String lastMessage;
  final bool isAnnouncement;
  final List<ServerMessage> messages;
}

class ServerVoiceLounge {
  const ServerVoiceLounge({
    required this.id,
    required this.title,
    required this.participants,
    this.rawJson = const <String, dynamic>{},
  });

  factory ServerVoiceLounge.fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw =
        json['participants'] as List<dynamic>? ?? <dynamic>[];
    return ServerVoiceLounge(
      id: json['id'] as String? ?? 'lounge_main',
      title: json['title'] as String? ?? 'Live Voice Lounge',
      participants: raw
          .whereType<Map<String, dynamic>>()
          .map(UserAccount.fromJson)
          .toList(),
      rawJson: json,
    );
  }

  final String id;
  final String title;
  final List<UserAccount> participants;
  final Map<String, dynamic> rawJson;
}

class ChatService {
  ChatService({String? baseUrl, http.Client? client})
    : _explicitBaseUrl = baseUrl,
      _client = client ?? http.Client();

  final String? _explicitBaseUrl;
  String get baseUrl => _explicitBaseUrl ?? ApiConfig.baseUrl;
  final http.Client _client;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _manualDisconnect = false;
  int _reconnectAttempts = 0;
  Set<String> lastOnlineUserIds = <String>{};

  Future<List<UserAccount>> searchUsers(
    String token, {
    String query = '',
  }) async {
    final Uri uri = Uri.parse('$baseUrl/api/users').replace(
      queryParameters: query.trim().isEmpty
          ? null
          : <String, String>{'q': query.trim()},
    );
    final http.Response res = await _client
        .get(
          uri,
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to load users');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic>? onlineRaw = json['onlineUserIds'] as List<dynamic>?;
    if (onlineRaw != null) {
      lastOnlineUserIds = onlineRaw.whereType<String>().toSet();
    }
    final List<dynamic> raw = json['users'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(UserAccount.fromJson)
        .toList();
  }

  Future<List<ServerConversation>> fetchConversations(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/chats'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to load conversations');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic>? onlineRaw = json['onlineUserIds'] as List<dynamic>?;
    if (onlineRaw != null) {
      lastOnlineUserIds = onlineRaw.whereType<String>().toSet();
    }
    final List<dynamic> raw =
        json['conversations'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ServerConversation.fromJson)
        .toList();
  }

  Future<ServerConversation> startConversation(
    String token,
    String peerId,
  ) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/chats/start'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'peerId': peerId}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to start conversation');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerConversation.fromJson(
      json['conversation'] as Map<String, dynamic>,
    );
  }

  Future<UploadedFileResult> uploadFile(
    String token, {
    required String fileName,
    required List<int> bytes,
    String mimeType = 'application/octet-stream',
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/uploads'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'fileName': fileName,
            'mimeType': mimeType,
            'dataBase64': base64Encode(bytes),
          }),
        )
        .timeout(const Duration(seconds: 90));
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 401) {
      throw Exception('Authentication required');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(json['error'] as String? ?? 'Failed to upload file');
    }
    final String relUrl = json['url'] as String? ?? '';
    return UploadedFileResult(
      url: relUrl.startsWith('http') ? relUrl : '$baseUrl$relUrl',
      fileName: json['fileName'] as String? ?? fileName,
      fileSize: json['fileSize'] as String? ?? '',
      mimeType: json['mimeType'] as String? ?? mimeType,
      kind: json['kind'] as String? ?? 'file',
    );
  }

  Future<void> clearConversationMessages(
    String token,
    String conversationId,
  ) async {
    final http.Response res = await _client
        .delete(
          Uri.parse(
            '$baseUrl/api/chats/${Uri.encodeComponent(conversationId)}/messages',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to clear messages');
    }
  }

  Future<void> deleteConversationMessage(
    String token,
    String conversationId,
    String messageId,
  ) async {
    final http.Response res = await _client
        .delete(
          Uri.parse(
            '$baseUrl/api/chats/${Uri.encodeComponent(conversationId)}/messages/${Uri.encodeComponent(messageId)}',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to delete message');
    }
  }

  Future<ServerMessage> sendMessage(
    String token, {
    required String conversationId,
    required String text,
    String type = 'text',
    String? fileName,
    String? fileSize,
    String? fileUrl,
    String? mimeType,
    String? voiceDuration,
    bool isViewOnce = false,
    Map<String, dynamic>? meta,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/chats/${Uri.encodeComponent(conversationId)}/messages',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'text': text,
            'type': type,
            if (fileName != null) 'fileName': fileName,
            if (fileSize != null) 'fileSize': fileSize,
            if (fileUrl != null) 'fileUrl': fileUrl,
            if (mimeType != null) 'mimeType': mimeType,
            if (voiceDuration != null) 'voiceDuration': voiceDuration,
            if (isViewOnce) 'isViewOnce': true,
            if (meta != null) 'meta': meta,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode == 401) {
      throw Exception('Authentication required');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to send message');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerMessage.fromJson(json['message'] as Map<String, dynamic>);
  }

  Future<List<ServerChannel>> fetchChannels(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/channels'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to load channels');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> raw = json['channels'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ServerChannel.fromJson)
        .toList();
  }

  Future<ServerChannel> createChannel(
    String token, {
    required String slug,
    required String subtitle,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/channels'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'slug': slug,
            'subtitle': subtitle,
          }),
        )
        .timeout(const Duration(seconds: 8));
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(json['error'] as String? ?? 'Failed to create channel');
    }
    return ServerChannel.fromJson(json['channel'] as Map<String, dynamic>);
  }

  Future<ServerChannel> postChannelMessage(
    String token, {
    required String channelId,
    required String text,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/channels/${Uri.encodeComponent(channelId)}/messages',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'text': text}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to post channel message');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerChannel.fromJson(json['channel'] as Map<String, dynamic>);
  }

  Future<ServerChannel> renameChannel(
    String token, {
    required String channelId,
    required String slug,
    required String subtitle,
  }) async {
    final http.Response res = await _client
        .patch(
          Uri.parse('$baseUrl/api/channels/${Uri.encodeComponent(channelId)}'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'slug': slug,
            'subtitle': subtitle,
          }),
        )
        .timeout(const Duration(seconds: 8));
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(json['error'] as String? ?? 'Failed to rename channel');
    }
    return ServerChannel.fromJson(json['channel'] as Map<String, dynamic>);
  }

  Future<ServerVoiceLounge> fetchVoiceLounge(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/voice-lounge'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to load voice lounge');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<ServerVoiceLounge> joinVoiceLounge(String token) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/voice-lounge/join'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to join voice lounge');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<ServerVoiceLounge> leaveVoiceLounge(String token) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/voice-lounge/leave'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to leave voice lounge');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<ServerVoiceLounge> renameVoiceLounge(
    String token,
    String title,
  ) async {
    final http.Response res = await _client
        .patch(
          Uri.parse('$baseUrl/api/voice-lounge'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'title': title}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to rename voice lounge');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<ServerVoiceLounge> voiceLoungeAction(
    String token,
    Map<String, dynamic> body,
  ) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/voice-lounge/action'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed voice lounge action');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<void> deleteChannel(String token, String channelId) async {
    final http.Response res = await _client
        .delete(
          Uri.parse('$baseUrl/api/channels/${Uri.encodeComponent(channelId)}'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to delete channel');
    }
  }

  Future<List<ServerVoiceLounge>> fetchVoiceLounges(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/voice-lounges'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to fetch voice lounges');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> raw = json['lounges'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ServerVoiceLounge.fromJson)
        .toList();
  }

  Future<ServerVoiceLounge> createVoiceLoungeRoom(
    String token, {
    required String title,
    String category = 'Trending',
    String notice = '',
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/voice-lounges'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'title': title,
            'category': category,
            'notice': notice,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to create room');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<ServerVoiceLounge> updateVoiceLoungeRoom(
    String token,
    String roomId, {
    String? title,
    String? category,
    String? notice,
  }) async {
    final http.Response res = await _client
        .patch(
          Uri.parse('$baseUrl/api/voice-lounges/${Uri.encodeComponent(roomId)}'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            if (title != null) 'title': title,
            if (category != null) 'category': category,
            if (notice != null) 'notice': notice,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to update room');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<void> deleteVoiceLoungeRoom(String token, String roomId) async {
    final http.Response res = await _client
        .delete(
          Uri.parse('$baseUrl/api/voice-lounges/${Uri.encodeComponent(roomId)}'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to delete room');
    }
  }

  Future<ServerVoiceLounge> operateVoiceLoungeRoom(
    String token,
    String roomId,
    String op, [
    Map<String, dynamic>? body,
  ]) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/voice-lounges/${Uri.encodeComponent(roomId)}/$op',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(body ?? <String, dynamic>{}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed voice lounge op');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerVoiceLounge.fromJson(json['lounge'] as Map<String, dynamic>);
  }

  Future<List<ServerGroupInfo>> fetchGroups(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/groups'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to fetch groups');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> raw = json['groups'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ServerGroupInfo.fromJson)
        .toList();
  }

  Future<ServerGroupInfo> createServerGroup(
    String token, {
    required String name,
    String description = '',
    required bool isPublic,
    List<String> memberIds = const <String>[],
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/groups'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'name': name,
            'description': description,
            'isPublic': isPublic,
            'memberIds': memberIds,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to create group');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerGroupInfo.fromJson(json['group'] as Map<String, dynamic>);
  }

  Future<ServerGroupInfo> updateServerGroup(
    String token,
    String groupId, {
    String? name,
    String? description,
    bool? isPublic,
  }) async {
    final http.Response res = await _client
        .patch(
          Uri.parse('$baseUrl/api/groups/${Uri.encodeComponent(groupId)}'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            if (name != null) 'name': name,
            if (description != null) 'description': description,
            if (isPublic != null) 'isPublic': isPublic,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to update group');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerGroupInfo.fromJson(json['group'] as Map<String, dynamic>);
  }

  Future<void> deleteServerGroup(String token, String groupId) async {
    final http.Response res = await _client
        .delete(
          Uri.parse('$baseUrl/api/groups/${Uri.encodeComponent(groupId)}'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to delete group');
    }
  }

  Future<ServerGroupInfo> joinOrLeaveGroup(
    String token,
    String groupId,
    bool join,
  ) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/groups/${Uri.encodeComponent(groupId)}/${join ? 'join' : 'leave'}',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed group op');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return ServerGroupInfo.fromJson(json['group'] as Map<String, dynamic>);
  }

  Future<List<LiveRoom>> fetchLiveRooms(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/live/rooms'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to load live rooms');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> list = json['rooms'] as List<dynamic>? ?? <dynamic>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(LiveRoom.fromJson)
        .toList();
  }

  Future<LiveRoom> createLiveRoom(
    String token, {
    required String title,
    String mode = 'voice',
    String layout = 'nine_seat',
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'title': title,
            'mode': mode,
            'layout': layout,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to create live room');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveRoom.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<LiveRoom> joinLiveRoom(
    String token,
    String roomId, {
    bool asSpeaker = false,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/join'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'asSpeaker': asSpeaker}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to join live room');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveRoom.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<void> leaveLiveRoom(String token, String roomId) async {
    await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/leave'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
  }

  Future<LiveRoom> updateLiveRoomSeat(
    String token, {
    required String roomId,
    required int seatIndex,
    required String action,
    String? targetUserId,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/seat'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'seatIndex': seatIndex,
            'action': action,
            if (targetUserId != null) 'targetUserId': targetUserId,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to update seat');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveRoom.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<LiveRoom> updateLiveRoomHand(
    String token, {
    required String roomId,
    required String action,
    String? targetUserId,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/hand'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'action': action,
            if (targetUserId != null) 'targetUserId': targetUserId,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to update hand raise');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveRoom.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<LiveRoom> updateLiveRoomMode(
    String token, {
    required String roomId,
    String? title,
    String? mode,
    String? layout,
    String? bigScreenUserId,
    bool? pkActive,
    String? pkRightName,
    bool pkReset = false,
    List<LiveGoalItem>? goals,
  }) async {
    final http.Response res = await _client
        .patch(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/mode'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            if (title != null) 'title': title,
            if (mode != null) 'mode': mode,
            if (layout != null) 'layout': layout,
            if (bigScreenUserId != null) 'bigScreenUserId': bigScreenUserId,
            if (pkActive != null) 'pkActive': pkActive,
            if (pkRightName != null) 'pkRightName': pkRightName,
            if (pkReset) 'pkReset': true,
            if (goals != null)
              'goals': goals.map((LiveGoalItem g) => g.toJson()).toList(),
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to update live mode');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveRoom.fromJson(json['room'] as Map<String, dynamic>);
  }

  Future<LiveChatMessage?> sendLiveRoomChat(
    String token, {
    required String roomId,
    required String text,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/chat'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'text': text}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final dynamic decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic> &&
        decoded['message'] is Map<String, dynamic>) {
      return LiveChatMessage.fromJson(
        decoded['message'] as Map<String, dynamic>,
      );
    }
    return null;
  }

  Future<LiveRoom?> likeLiveRoom(String token, String roomId) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/like'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) return null;
    final dynamic decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic> &&
        decoded['room'] is Map<String, dynamic>) {
      return LiveRoom.fromJson(decoded['room'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<UserAccount?> sendLiveRoomGift(
    String token, {
    required String roomId,
    required String giftName,
    required String emoji,
    required int points,
    required String side,
    String? recipientId,
    String? recipientName,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/gift'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'giftName': giftName,
            'emoji': emoji,
            'points': points,
            'side': side,
            if (recipientId != null && recipientId.isNotEmpty)
              'recipientId': recipientId,
            if (recipientName != null && recipientName.isNotEmpty)
              'recipientName': recipientName,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Not enough coins or failed to send gift');
    }
    final dynamic decoded = jsonDecode(res.body);
    if (decoded is Map<String, dynamic> &&
        decoded['user'] is Map<String, dynamic>) {
      return UserAccount.fromJson(decoded['user'] as Map<String, dynamic>);
    }
    return null;
  }

  Future<void> sendLiveRoomReaction(
    String token, {
    required String roomId,
    required String emoji,
    required String label,
  }) async {
    await _client
        .post(
          Uri.parse('$baseUrl/api/live/rooms/${Uri.encodeComponent(roomId)}/reaction'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'emoji': emoji, 'label': label}),
        )
        .timeout(const Duration(seconds: 8));
  }

  Future<UserAccount> topUpWallet(String token, int amount) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/wallet/topup'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'amount': amount}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to top up coins');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<UserAccount> resetLevel(String token) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/wallet/reset-level'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to reset level');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<WalletRechargeRequest> submitRechargeRequest(
    String token, {
    required int coins,
    required int bonus,
    required String currency,
    required String localPrice,
    required String paymentMethod,
    required String reference,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/wallet/recharge-request'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'coins': coins,
            'bonus': bonus,
            'currency': currency,
            'localPrice': localPrice,
            'paymentMethod': paymentMethod,
            'reference': reference,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to submit recharge request');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return WalletRechargeRequest.fromJson(
      json['request'] as Map<String, dynamic>,
    );
  }

  Future<List<WalletRechargeRequest>> fetchWalletRequests(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/wallet/requests'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return <WalletRechargeRequest>[];
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> raw = json['requests'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(WalletRechargeRequest.fromJson)
        .toList();
  }

  Future<UserAccount> approveWalletRequest(
    String token,
    String requestId,
  ) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/wallet/requests/${Uri.encodeComponent(requestId)}/approve',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to approve request');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<void> rejectWalletRequest(String token, String requestId) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/wallet/requests/${Uri.encodeComponent(requestId)}/reject',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to reject request');
    }
  }

  Future<UserAccount> applyVerifiedBadge(String token, String tier) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/verified/apply'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{'tier': tier}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to activate verified badge');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<String?> sendLiveProfileOtp(
    String token, {
    required String email,
    required String phone,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/profile/send-otp'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'email': email,
            'phone': phone,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to send OTP');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return json['devOtp'] as String?;
  }

  Future<UserAccount> verifyLiveProfileOtp(
    String token, {
    required String email,
    required String phone,
    required String region,
    required String otp,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/profile/verify-otp'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'email': email,
            'phone': phone,
            'region': region,
            'otp': otp,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Invalid OTP');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<UserAccount> updateLiveProfile(
    String token, {
    required String name,
    required String liveUsername,
    required String email,
    required String phone,
    required String region,
    required String bio,
    String? avatarUrl,
    String? password,
  }) async {
    final http.Response res = await _client
        .patch(
          Uri.parse('$baseUrl/api/live/profile'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'name': name,
            'liveUsername': liveUsername,
            'email': email,
            'phone': phone,
            'region': region,
            'bio': bio,
            if (avatarUrl != null && avatarUrl.isNotEmpty) 'avatarUrl': avatarUrl,
            if (password != null && password.isNotEmpty) 'password': password,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to update live profile');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return UserAccount.fromJson(json['user'] as Map<String, dynamic>);
  }

  Future<List<LiveShortVideo>> fetchLiveVideos(String token) async {
    final http.Response res = await _client
        .get(
          Uri.parse('$baseUrl/api/live/videos'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return <LiveShortVideo>[];
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    final List<dynamic> raw = json['videos'] as List<dynamic>? ?? <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(LiveShortVideo.fromJson)
        .toList();
  }

  Future<LiveShortVideo> createLiveVideo(
    String token, {
    required String title,
    required String videoUrl,
  }) async {
    final http.Response res = await _client
        .post(
          Uri.parse('$baseUrl/api/live/videos'),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode(<String, dynamic>{
            'title': title,
            'videoUrl': videoUrl,
          }),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to create short video');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveShortVideo.fromJson(json['video'] as Map<String, dynamic>);
  }

  Future<LiveShortVideo> toggleLiveVideoLike(
    String token,
    String videoId,
  ) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/live/videos/${Uri.encodeComponent(videoId)}/like',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to like video');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveShortVideo.fromJson(json['video'] as Map<String, dynamic>);
  }

  Future<LiveShortVideo> recordLiveVideoView(
    String token,
    String videoId,
  ) async {
    final http.Response res = await _client
        .post(
          Uri.parse(
            '$baseUrl/api/live/videos/${Uri.encodeComponent(videoId)}/view',
          ),
          headers: <String, String>{
            'Authorization': 'Bearer $token',
            'Accept': 'application/json',
          },
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to record view');
    }
    final Map<String, dynamic> json =
        jsonDecode(res.body) as Map<String, dynamic>;
    return LiveShortVideo.fromJson(json['video'] as Map<String, dynamic>);
  }

  void connectWebSocket(
    String token, {
    required void Function(
      ServerConversation conversation,
      ServerMessage message,
    )
    onNewMessage,
    void Function(ServerChannel channel)? onChannelUpdated,
    void Function(Set<String> onlineUserIds)? onPresenceUpdated,
    void Function(String conversationId, String userId, bool isTyping)?
    onTypingUpdated,
    void Function(Map<String, dynamic> signal)? onCallSignal,
    void Function(String conversationId)? onChatCleared,
    void Function(String conversationId, String messageId)? onMessageDeleted,
    void Function(ServerVoiceLounge lounge)? onVoiceLoungeUpdated,
    void Function(UserAccount user)? onUserUpdated,
    void Function(List<LiveRoom> rooms)? onLiveRoomsUpdated,
    void Function(String roomId, LiveChatMessage message)? onLiveRoomChat,
    void Function(String roomId, LiveGiftEvent gift)? onLiveRoomGift,
    void Function(String roomId, LiveReactionEvent reaction)? onLiveRoomReaction,
    void Function(String roomId, String targetUserId, String hostName)?
        onLiveRoomCameraRequest,
    void Function(String channelId)? onChannelDeleted,
    void Function(List<ServerVoiceLounge> lounges)? onVoiceLoungesUpdated,
    void Function()? onGroupsUpdated,
  }) {
    disconnectWebSocket();
    _manualDisconnect = false;
    final String wsBase = baseUrl
        .replaceFirst('https://', 'wss://')
        .replaceFirst('http://', 'ws://');
    final Uri wsUri = Uri.parse('$wsBase/ws')
        .replace(queryParameters: <String, String>{'token': token});

    void scheduleReconnect() {
      if (_manualDisconnect || _reconnectTimer != null) return;
      final int delaySeconds = (3 * (1 << _reconnectAttempts.clamp(0, 4)))
          .clamp(3, 30);
      _reconnectAttempts++;
      _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
        _reconnectTimer = null;
        if (!_manualDisconnect) {
          connectWebSocket(
            token,
            onNewMessage: onNewMessage,
            onChannelUpdated: onChannelUpdated,
            onPresenceUpdated: onPresenceUpdated,
            onTypingUpdated: onTypingUpdated,
            onCallSignal: onCallSignal,
            onChatCleared: onChatCleared,
            onMessageDeleted: onMessageDeleted,
            onVoiceLoungeUpdated: onVoiceLoungeUpdated,
            onUserUpdated: onUserUpdated,
            onLiveRoomsUpdated: onLiveRoomsUpdated,
            onLiveRoomChat: onLiveRoomChat,
            onLiveRoomGift: onLiveRoomGift,
            onLiveRoomReaction: onLiveRoomReaction,
            onLiveRoomCameraRequest: onLiveRoomCameraRequest,
            onChannelDeleted: onChannelDeleted,
            onVoiceLoungesUpdated: onVoiceLoungesUpdated,
            onGroupsUpdated: onGroupsUpdated,
          );
        }
      });
    }

    try {
      final WebSocketChannel ch = WebSocketChannel.connect(wsUri);
      _channel = ch;
      ch.ready
          .then((_) {
            if (_manualDisconnect || _channel != ch) return;
            _reconnectAttempts = 0;
            _pingTimer?.cancel();
            _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
              try {
                _channel?.sink.add(
                  jsonEncode(<String, dynamic>{'type': 'ping'}),
                );
              } catch (_) {}
            });
          })
          .catchError((Object _) {
            // Handled by stream onError/onDone
          });
      _wsSub = ch.stream.listen(
        (dynamic data) {
          _reconnectAttempts = 0;
          if (data is! String) return;
          try {
            final Map<String, dynamic> event =
                jsonDecode(data) as Map<String, dynamic>;
            final String? type = event['type'] as String?;
            if (type == 'pong') {
              return;
            } else if (type == 'new_message') {
              final ServerConversation conv = ServerConversation.fromJson(
                event['conversation'] as Map<String, dynamic>,
              );
              final ServerMessage msg = ServerMessage.fromJson(
                event['message'] as Map<String, dynamic>,
              );
              onNewMessage(conv, msg);
            } else if ((type == 'channel_message' ||
                    type == 'channel_created' ||
                    type == 'channel_updated') &&
                onChannelUpdated != null) {
              final ServerChannel ch = ServerChannel.fromJson(
                event['channel'] as Map<String, dynamic>,
              );
              onChannelUpdated(ch);
            } else if (type == 'presence' && onPresenceUpdated != null) {
              final List<dynamic> ids =
                  event['onlineUserIds'] as List<dynamic>? ?? <dynamic>[];
              final Set<String> parsed = ids.whereType<String>().toSet();
              lastOnlineUserIds = parsed;
              onPresenceUpdated(parsed);
            } else if (type == 'typing' && onTypingUpdated != null) {
              final String convId = event['conversationId'] as String? ?? '';
              final String uid = event['userId'] as String? ?? '';
              final bool isTyping = event['isTyping'] as bool? ?? false;
              onTypingUpdated(convId, uid, isTyping);
            } else if (type == 'chat_cleared' && onChatCleared != null) {
              final String convId = event['conversationId'] as String? ?? '';
              if (convId.isNotEmpty) {
                onChatCleared(convId);
              }
            } else if (type == 'message_deleted' && onMessageDeleted != null) {
              final String convId = event['conversationId'] as String? ?? '';
              final String msgId = event['messageId'] as String? ?? '';
              if (convId.isNotEmpty && msgId.isNotEmpty) {
                onMessageDeleted(convId, msgId);
              }
            } else if (type == 'voice_lounge_updated' &&
                onVoiceLoungeUpdated != null) {
              final ServerVoiceLounge lounge = ServerVoiceLounge.fromJson(
                event['lounge'] as Map<String, dynamic>,
              );
              onVoiceLoungeUpdated(lounge);
            } else if (type == 'channel_deleted' && onChannelDeleted != null) {
              final String cid = event['channelId'] as String? ?? '';
              if (cid.isNotEmpty) onChannelDeleted(cid);
            } else if (type == 'voice_lounges_updated' &&
                onVoiceLoungesUpdated != null) {
              final List<dynamic> raw =
                  event['lounges'] as List<dynamic>? ?? <dynamic>[];
              onVoiceLoungesUpdated(
                raw
                    .whereType<Map<String, dynamic>>()
                    .map(ServerVoiceLounge.fromJson)
                    .toList(),
              );
            } else if (type == 'groups_updated' && onGroupsUpdated != null) {
              onGroupsUpdated();
            } else if (type == 'live_rooms_updated' &&
                onLiveRoomsUpdated != null) {
              final List<dynamic> raw =
                  event['rooms'] as List<dynamic>? ?? <dynamic>[];
              final List<LiveRoom> rooms = raw
                  .whereType<Map<String, dynamic>>()
                  .map(LiveRoom.fromJson)
                  .toList();
              onLiveRoomsUpdated(rooms);
            } else if (type == 'live_room_chat' && onLiveRoomChat != null) {
              final String roomId = event['roomId'] as String? ?? '';
              final dynamic rawMsg = event['message'];
              if (roomId.isNotEmpty && rawMsg is Map<String, dynamic>) {
                onLiveRoomChat(roomId, LiveChatMessage.fromJson(rawMsg));
              }
            } else if (type == 'live_room_gift' && onLiveRoomGift != null) {
              final String roomId = event['roomId'] as String? ?? '';
              final dynamic rawGift = event['gift'];
              if (roomId.isNotEmpty && rawGift is Map<String, dynamic>) {
                onLiveRoomGift(roomId, LiveGiftEvent.fromJson(rawGift));
              }
            } else if (type == 'live_room_reaction' &&
                onLiveRoomReaction != null) {
              final String roomId = event['roomId'] as String? ?? '';
              if (roomId.isNotEmpty) {
                onLiveRoomReaction(
                  roomId,
                  LiveReactionEvent(
                    senderName: event['senderName'] as String? ?? 'Guest',
                    emoji: event['emoji'] as String? ?? '👏',
                    label: event['label'] as String? ?? 'Applause',
                  ),
                );
              }
            } else if (type == 'live_room_camera_request' &&
                onLiveRoomCameraRequest != null) {
              final String roomId = event['roomId'] as String? ?? '';
              final String targetUserId =
                  event['targetUserId'] as String? ?? '';
              final String hostName = event['hostName'] as String? ?? 'Host';
              if (roomId.isNotEmpty && targetUserId.isNotEmpty) {
                onLiveRoomCameraRequest(roomId, targetUserId, hostName);
              }
            } else if (type == 'user_updated' && onUserUpdated != null) {
              final UserAccount u = UserAccount.fromJson(
                event['user'] as Map<String, dynamic>,
              );
              onUserUpdated(u);
            } else if ((type == 'call_offer' ||
                    type == 'call_ringing' ||
                    type == 'call_answer' ||
                    type == 'call_ice' ||
                    type == 'call_end' ||
                    type == 'call_hand_raise' ||
                    type == 'call_reaction' ||
                    type == 'call_blur_state' ||
                    type == 'call_screen_share' ||
                    type == 'call_transfer_offer' ||
                    type == 'call_transfer_status' ||
                    type == 'call_transfer_completed' ||
                    type == 'lounge_offer' ||
                    type == 'lounge_answer' ||
                    type == 'lounge_ice') &&
                onCallSignal != null) {
              onCallSignal(event);
            }
          } catch (_) {}
        },
        onError: (_) {
          _pingTimer?.cancel();
          _pingTimer = null;
          scheduleReconnect();
        },
        onDone: () {
          _pingTimer?.cancel();
          _pingTimer = null;
          scheduleReconnect();
        },
        cancelOnError: true,
      );
    } catch (_) {
      scheduleReconnect();
    }
  }

  void sendTyping(String conversationId, bool isTyping) {
    try {
      _channel?.sink.add(
        jsonEncode(<String, dynamic>{
          'type': 'typing',
          'conversationId': conversationId,
          'isTyping': isTyping,
        }),
      );
    } catch (_) {}
  }

  void sendCallSignal(Map<String, dynamic> payload) {
    try {
      _channel?.sink.add(jsonEncode(payload));
    } catch (_) {}
  }

  void disconnectWebSocket() {
    _manualDisconnect = true;
    _reconnectAttempts = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _wsSub?.cancel();
    _wsSub = null;
    _channel?.sink.close();
    _channel = null;
  }

  void dispose() {
    disconnectWebSocket();
    _client.close();
  }
}

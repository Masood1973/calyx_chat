import 'package:flutter/foundation.dart';

enum MessageType { text, voiceNote, file, image, video }

@immutable
class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.handle,
    required this.phone,
    required this.bio,
    required this.statusText,
    required this.avatarAsset,
    this.hdAvatarAsset,
    this.isOnline = false,
    this.isVerified = false,
    this.isSupportShield = false,
    this.isGroup = false,
    this.groupMemberAvatars = const <String>[],
    this.muted = false,
    this.blocked = false,
    this.sharedMediaCount = 142,
    this.lastActiveLabel = 'Online',
  });

  final String id;
  final String name;
  final String handle;
  final String phone;
  final String bio;
  final String statusText;
  final String avatarAsset;
  final String? hdAvatarAsset;
  final bool isOnline;
  final bool isVerified;
  final bool isSupportShield;
  final bool isGroup;
  final List<String> groupMemberAvatars;
  final bool muted;
  final bool blocked;
  final int sharedMediaCount;
  final String lastActiveLabel;

  Contact copyWith({
    bool? muted,
    bool? blocked,
    bool? isOnline,
    String? lastActiveLabel,
  }) {
    return Contact(
      id: id,
      name: name,
      handle: handle,
      phone: phone,
      bio: bio,
      statusText: statusText,
      avatarAsset: avatarAsset,
      hdAvatarAsset: hdAvatarAsset,
      isOnline: isOnline ?? this.isOnline,
      isVerified: isVerified,
      isSupportShield: isSupportShield,
      isGroup: isGroup,
      groupMemberAvatars: groupMemberAvatars,
      muted: muted ?? this.muted,
      blocked: blocked ?? this.blocked,
      sharedMediaCount: sharedMediaCount,
      lastActiveLabel: lastActiveLabel ?? this.lastActiveLabel,
    );
  }
}

@immutable
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderName,
    required this.senderAvatar,
    required this.text,
    required this.timestamp,
    required this.isMe,
    this.isRead = true,
    this.type = MessageType.text,
    this.voiceDuration,
    this.voiceTranscript,
    this.voiceAccuracy,
    this.waveform = const <double>[],
    this.fileName,
    this.fileSize,
    this.mediaAsset,
    this.fileUrl,
    this.mimeType,
  });

  final String id;
  final String senderName;
  final String senderAvatar;
  final String text;
  final String timestamp;
  final bool isMe;
  final bool isRead;
  final MessageType type;
  final String? voiceDuration;
  final String? voiceTranscript;
  final String? voiceAccuracy;
  final List<double> waveform;
  final String? fileName;
  final String? fileSize;
  final String? mediaAsset;
  final String? fileUrl;
  final String? mimeType;
}

@immutable
class Conversation {
  const Conversation({
    required this.id,
    required this.contact,
    required this.messages,
    required this.lastTime,
    this.unreadCount = 0,
    this.previewOverride,
  });

  final String id;
  final Contact contact;
  final List<ChatMessage> messages;
  final String lastTime;
  final int unreadCount;
  final String? previewOverride;

  String get lastMessagePreview {
    if (previewOverride != null && messages.isEmpty) return previewOverride!;
    if (messages.isEmpty) return '';
    final ChatMessage last = messages.last;
    switch (last.type) {
      case MessageType.voiceNote:
        return 'Sent an audio message · ${last.voiceDuration ?? '0:14'}';
      case MessageType.file:
        return 'Shared ${last.fileName ?? 'a file'}';
      case MessageType.image:
        return last.text.isNotEmpty ? last.text : 'Attached photo';
      case MessageType.video:
        return 'Shared video · ${last.fileName ?? 'clip'}';
      case MessageType.text:
        return last.text;
    }
  }

  Conversation copyWith({
    Contact? contact,
    List<ChatMessage>? messages,
    String? lastTime,
    int? unreadCount,
  }) {
    return Conversation(
      id: id,
      contact: contact ?? this.contact,
      messages: messages ?? this.messages,
      lastTime: lastTime ?? this.lastTime,
      unreadCount: unreadCount ?? this.unreadCount,
      previewOverride: previewOverride,
    );
  }
}

@immutable
class CommunityChannel {
  const CommunityChannel({
    required this.id,
    required this.slug,
    required this.subtitle,
    required this.memberCountLabel,
    required this.lastSender,
    required this.lastMessage,
    this.hasUnread = false,
    this.isAnnouncement = false,
    this.messages = const <ChatMessage>[],
  });

  final String id;
  final String slug;
  final String subtitle;
  final String memberCountLabel;
  final String lastSender;
  final String lastMessage;
  final bool hasUnread;
  final bool isAnnouncement;
  final List<ChatMessage> messages;
}

@immutable
class VoiceLounge {
  const VoiceLounge({
    required this.id,
    required this.title,
    required this.speakers,
    required this.listenerCount,
    this.isJoined = false,
  });

  final String id;
  final String title;
  final List<Contact> speakers;
  final int listenerCount;
  final bool isJoined;

  VoiceLounge copyWith({
    String? title,
    List<Contact>? speakers,
    bool? isJoined,
    int? listenerCount,
  }) {
    return VoiceLounge(
      id: id,
      title: title ?? this.title,
      speakers: speakers ?? this.speakers,
      listenerCount: listenerCount ?? this.listenerCount,
      isJoined: isJoined ?? this.isJoined,
    );
  }
}

@immutable
class CallRecord {
  const CallRecord({
    required this.id,
    required this.contact,
    required this.timeLabel,
    required this.durationLabel,
    this.isVideo = false,
    this.isIncoming = true,
    this.isMissed = false,
    this.isGroup = false,
  });

  final String id;
  final Contact contact;
  final String timeLabel;
  final String durationLabel;
  final bool isVideo;
  final bool isIncoming;
  final bool isMissed;
  final bool isGroup;
}

@immutable
class SharedMediaItem {
  const SharedMediaItem({
    required this.id,
    required this.title,
    required this.sizeLabel,
    required this.assetPath,
    required this.dateLabel,
    this.isDocument = false,
  });

  final String id;
  final String title;
  final String sizeLabel;
  final String assetPath;
  final String dateLabel;
  final bool isDocument;
}

@immutable
class SecuritySettings {
  const SecuritySettings({
    this.e2eEncrypted = true,
    this.disappearingMessages = '24 Hours',
    this.biometricAppLock = true,
    this.twoStepVerification = true,
    this.lastSeenPrivacy = 'My Contacts',
    this.readReceipts = true,
  });

  final bool e2eEncrypted;
  final String disappearingMessages;
  final bool biometricAppLock;
  final bool twoStepVerification;
  final String lastSeenPrivacy;
  final bool readReceipts;

  SecuritySettings copyWith({
    bool? e2eEncrypted,
    String? disappearingMessages,
    bool? biometricAppLock,
    bool? twoStepVerification,
    String? lastSeenPrivacy,
    bool? readReceipts,
  }) {
    return SecuritySettings(
      e2eEncrypted: e2eEncrypted ?? this.e2eEncrypted,
      disappearingMessages: disappearingMessages ?? this.disappearingMessages,
      biometricAppLock: biometricAppLock ?? this.biometricAppLock,
      twoStepVerification: twoStepVerification ?? this.twoStepVerification,
      lastSeenPrivacy: lastSeenPrivacy ?? this.lastSeenPrivacy,
      readReceipts: readReceipts ?? this.readReceipts,
    );
  }
}

@immutable
class UserAccount {
  const UserAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.handle,
    required this.createdAt,
    this.bio = '',
  });

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Calyx User',
      email: json['email'] as String? ?? '',
      handle: json['handle'] as String? ?? '@calyx.user',
      createdAt: json['createdAt'] as String? ?? '',
      bio: json['bio'] as String? ?? '',
    );
  }

  final String id;
  final String name;
  final String email;
  final String handle;
  final String createdAt;
  final String bio;
}

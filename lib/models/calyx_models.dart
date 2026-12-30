import 'package:flutter/foundation.dart';

enum MessageType {
  text,
  voiceNote,
  file,
  image,
  video,
  poll,
  event,
  location,
  contactCard,
}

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
    this.isFavorite = false,
    this.customList,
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
  final bool isFavorite;
  final String? customList;
  final int sharedMediaCount;
  final String lastActiveLabel;

  Contact copyWith({
    String? name,
    String? handle,
    String? bio,
    String? avatarAsset,
    bool? muted,
    bool? blocked,
    bool? isOnline,
    bool? isFavorite,
    String? customList,
    String? lastActiveLabel,
  }) {
    return Contact(
      id: id,
      name: name ?? this.name,
      handle: handle ?? this.handle,
      phone: phone,
      bio: bio ?? this.bio,
      statusText: statusText,
      avatarAsset: avatarAsset ?? this.avatarAsset,
      hdAvatarAsset: hdAvatarAsset,
      isOnline: isOnline ?? this.isOnline,
      isVerified: isVerified,
      isSupportShield: isSupportShield,
      isGroup: isGroup,
      groupMemberAvatars: groupMemberAvatars,
      muted: muted ?? this.muted,
      blocked: blocked ?? this.blocked,
      isFavorite: isFavorite ?? this.isFavorite,
      customList: customList ?? this.customList,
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
    this.replyToId,
    this.replyToSender,
    this.replyToText,
    this.reactions = const <String, int>{},
    this.isStarred = false,
    this.isPinned = false,
    this.isEdited = false,
    this.isViewOnce = false,
    this.viewOnceOpened = false,
    this.pollOptions = const <String>[],
    this.pollVotes = const <String, int>{},
    this.eventDateTime,
    this.eventRsvpStatus,
    this.locationLabel,
    this.sharedContactName,
    this.sharedContactPhone,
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
  final String? replyToId;
  final String? replyToSender;
  final String? replyToText;
  final Map<String, int> reactions;
  final bool isStarred;
  final bool isPinned;
  final bool isEdited;
  final bool isViewOnce;
  final bool viewOnceOpened;
  final List<String> pollOptions;
  final Map<String, int> pollVotes;
  final String? eventDateTime;
  final String? eventRsvpStatus;
  final String? locationLabel;
  final String? sharedContactName;
  final String? sharedContactPhone;

  ChatMessage copyWith({
    String? text,
    bool? isRead,
    Map<String, int>? reactions,
    bool? isStarred,
    bool? isPinned,
    bool? isEdited,
    bool? isViewOnce,
    bool? viewOnceOpened,
    Map<String, int>? pollVotes,
    String? eventRsvpStatus,
  }) {
    return ChatMessage(
      id: id,
      senderName: senderName,
      senderAvatar: senderAvatar,
      text: text ?? this.text,
      timestamp: timestamp,
      isMe: isMe,
      isRead: isRead ?? this.isRead,
      type: type,
      voiceDuration: voiceDuration,
      voiceTranscript: voiceTranscript,
      voiceAccuracy: voiceAccuracy,
      waveform: waveform,
      fileName: fileName,
      fileSize: fileSize,
      mediaAsset: mediaAsset,
      fileUrl: fileUrl,
      mimeType: mimeType,
      replyToId: replyToId,
      replyToSender: replyToSender,
      replyToText: replyToText,
      reactions: reactions ?? this.reactions,
      isStarred: isStarred ?? this.isStarred,
      isPinned: isPinned ?? this.isPinned,
      isEdited: isEdited ?? this.isEdited,
      isViewOnce: isViewOnce ?? this.isViewOnce,
      viewOnceOpened: viewOnceOpened ?? this.viewOnceOpened,
      pollOptions: pollOptions,
      pollVotes: pollVotes ?? this.pollVotes,
      eventDateTime: eventDateTime,
      eventRsvpStatus: eventRsvpStatus ?? this.eventRsvpStatus,
      locationLabel: locationLabel,
      sharedContactName: sharedContactName,
      sharedContactPhone: sharedContactPhone,
    );
  }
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
    this.disappearingTimer,
    this.wallpaperId,
    this.themeColorValue,
    this.pinnedMessageId,
    this.muteLabel,
    this.groupDescription,
    this.onlyAdminsCanSend = false,
    this.approveNewMembers = false,
    this.inviteLink,
  });

  final String id;
  final Contact contact;
  final List<ChatMessage> messages;
  final String lastTime;
  final int unreadCount;
  final String? previewOverride;
  final String? disappearingTimer;
  final String? wallpaperId;
  final int? themeColorValue;
  final String? pinnedMessageId;
  final String? muteLabel;
  final String? groupDescription;
  final bool onlyAdminsCanSend;
  final bool approveNewMembers;
  final String? inviteLink;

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
      case MessageType.poll:
        return 'Poll: ${last.text}';
      case MessageType.event:
        return 'Event: ${last.text}';
      case MessageType.location:
        return 'Shared location: ${last.locationLabel ?? 'Pin'}';
      case MessageType.contactCard:
        return 'Shared contact: ${last.sharedContactName ?? 'Contact'}';
      case MessageType.text:
        return last.text;
    }
  }

  Conversation copyWith({
    Contact? contact,
    List<ChatMessage>? messages,
    String? lastTime,
    int? unreadCount,
    String? disappearingTimer,
    String? wallpaperId,
    int? themeColorValue,
    String? pinnedMessageId,
    bool clearPinnedMessage = false,
    String? muteLabel,
    String? groupDescription,
    bool? onlyAdminsCanSend,
    bool? approveNewMembers,
    String? inviteLink,
  }) {
    return Conversation(
      id: id,
      contact: contact ?? this.contact,
      messages: messages ?? this.messages,
      lastTime: lastTime ?? this.lastTime,
      unreadCount: unreadCount ?? this.unreadCount,
      previewOverride: previewOverride,
      disappearingTimer: disappearingTimer ?? this.disappearingTimer,
      wallpaperId: wallpaperId ?? this.wallpaperId,
      themeColorValue: themeColorValue ?? this.themeColorValue,
      pinnedMessageId: clearPinnedMessage
          ? null
          : (pinnedMessageId ?? this.pinnedMessageId),
      muteLabel: muteLabel ?? this.muteLabel,
      groupDescription: groupDescription ?? this.groupDescription,
      onlyAdminsCanSend: onlyAdminsCanSend ?? this.onlyAdminsCanSend,
      approveNewMembers: approveNewMembers ?? this.approveNewMembers,
      inviteLink: inviteLink ?? this.inviteLink,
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
    this.isRejected = false,
    this.isGroup = false,
  });

  final String id;
  final Contact contact;
  final String timeLabel;
  final String durationLabel;
  final bool isVideo;
  final bool isIncoming;
  final bool isMissed;
  final bool isRejected;
  final bool isGroup;

  String get statusLabel {
    if (isRejected) return 'Rejected';
    if (isMissed) return 'Missed';
    return isIncoming ? 'Incoming' : 'Outgoing';
  }

  CallRecord copyWith({
    String? durationLabel,
    bool? isMissed,
    bool? isRejected,
  }) {
    return CallRecord(
      id: id,
      contact: contact,
      timeLabel: timeLabel,
      durationLabel: durationLabel ?? this.durationLabel,
      isVideo: isVideo,
      isIncoming: isIncoming,
      isMissed: isMissed ?? this.isMissed,
      isRejected: isRejected ?? this.isRejected,
      isGroup: isGroup,
    );
  }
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
    this.phone = '',
    this.bio = '',
    this.avatarUrl = '',
    this.twoStepEnabled = false,
  });

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Calyx User',
      email: json['email'] as String? ?? '',
      handle: json['handle'] as String? ?? '@calyx.user',
      createdAt: json['createdAt'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      bio: json['bio'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      twoStepEnabled: json['twoStepEnabled'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final String email;
  final String handle;
  final String createdAt;
  final String phone;
  final String bio;
  final String avatarUrl;
  final bool twoStepEnabled;
}

@immutable
class ScheduledCall {
  const ScheduledCall({
    required this.id,
    required this.title,
    required this.contactName,
    required this.dateTimeLabel,
    this.isVideo = true,
  });

  final String id;
  final String title;
  final String contactName;
  final String dateTimeLabel;
  final bool isVideo;
}

@immutable
class CallLinkInfo {
  const CallLinkInfo({
    required this.url,
    required this.isVideo,
    required this.waitingRoom,
    required this.createdAt,
  });

  final String url;
  final bool isVideo;
  final bool waitingRoom;
  final String createdAt;
}

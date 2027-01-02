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
    String? phone,
    String? bio,
    String? statusText,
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
      phone: phone ?? this.phone,
      bio: bio ?? this.bio,
      statusText: statusText ?? this.statusText,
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
class VoiceLoungeSeat {
  const VoiceLoungeSeat({
    required this.index,
    this.user,
    this.isLocked = false,
    this.isMuted = false,
    this.isHost = false,
    this.isSpeaking = false,
    this.diamondsReceived = 0,
    this.timerEndsAtMs = 0,
  });

  final int index;
  final Contact? user;
  final bool isLocked;
  final bool isMuted;
  final bool isHost;
  final bool isSpeaking;
  final int diamondsReceived;
  final int timerEndsAtMs;

  VoiceLoungeSeat copyWith({
    Contact? user,
    bool clearUser = false,
    bool? isLocked,
    bool? isMuted,
    bool? isHost,
    bool? isSpeaking,
    int? diamondsReceived,
    int? timerEndsAtMs,
  }) {
    return VoiceLoungeSeat(
      index: index,
      user: clearUser ? null : (user ?? this.user),
      isLocked: isLocked ?? this.isLocked,
      isMuted: isMuted ?? this.isMuted,
      isHost: isHost ?? this.isHost,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      diamondsReceived: diamondsReceived ?? this.diamondsReceived,
      timerEndsAtMs: timerEndsAtMs ?? this.timerEndsAtMs,
    );
  }
}

@immutable
class VoiceLoungeRedPacket {
  const VoiceLoungeRedPacket({
    required this.id,
    required this.senderName,
    required this.totalDiamonds,
    required this.remainingDiamonds,
    required this.maxClaims,
    this.claimedUserIds = const <String>[],
  });

  final String id;
  final String senderName;
  final int totalDiamonds;
  final int remainingDiamonds;
  final int maxClaims;
  final List<String> claimedUserIds;
}

@immutable
class VoiceLoungeChatMsg {
  const VoiceLoungeChatMsg({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    this.senderAvatar = '',
    this.wealthLevel = 1,
    this.svipLevel = 0,
    this.fanBadge = '',
    this.isSystem = false,
  });

  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final String timestamp;
  final String senderAvatar;
  final int wealthLevel;
  final int svipLevel;
  final String fanBadge;
  final bool isSystem;
}

@immutable
class VoiceLoungePk {
  const VoiceLoungePk({
    this.active = false,
    this.leftLabel = 'Team Emerald',
    this.rightLabel = 'Team Gold',
    this.leftPoints = 0,
    this.rightPoints = 0,
    this.endsAtMs = 0,
  });

  final bool active;
  final String leftLabel;
  final String rightLabel;
  final int leftPoints;
  final int rightPoints;
  final int endsAtMs;
}

@immutable
class VoiceLoungeEvent {
  const VoiceLoungeEvent({
    required this.id,
    required this.title,
    required this.hostName,
    required this.scheduledAtMs,
  });

  final String id;
  final String title;
  final String hostName;
  final int scheduledAtMs;
}

@immutable
class VoiceLounge {
  const VoiceLounge({
    required this.id,
    required this.title,
    required this.speakers,
    required this.listenerCount,
    this.isJoined = false,
    this.category = 'Trending',
    this.hostId = '',
    this.hostName = 'Host',
    this.notice = 'Welcome to CalyxChat Voice Lounge! Be respectful & have fun.',
    this.seatCount = 8,
    this.roomLevel = 1,
    this.roomXp = 0,
    this.themeId = 'emerald',
    this.customWallpaperPath = '',
    this.pinCode = '',
    this.friendsOnly = false,
    this.slowModeSeconds = 0,
    this.blockedWords = const <String>[],
    this.adminIds = const <String>[],
    this.bannedIds = const <String>[],
    this.micQueueIds = const <String>[],
    this.seats = const <VoiceLoungeSeat>[],
    this.messages = const <VoiceLoungeChatMsg>[],
    this.redPackets = const <VoiceLoungeRedPacket>[],
    this.treasureProgress = 0,
    this.bgmTitle = 'Chill Lo-fi',
    this.bgmPlaying = false,
    this.bgmVolume = 0.4,
    this.voiceEffect = 'Natural',
    this.pk,
    this.scheduledEvents = const <VoiceLoungeEvent>[],
    this.fanClubMembers = const <String>[],
    this.cpPairs = const <String, String>{},
    this.familyName = 'Calyx Royals',
    this.familyPoints = 1250,
  });

  final String id;
  final String title;
  final List<Contact> speakers;
  final int listenerCount;
  final bool isJoined;
  final String category;
  final String hostId;
  final String hostName;
  final String notice;
  final int seatCount;
  final int roomLevel;
  final int roomXp;
  final String themeId;
  final String customWallpaperPath;
  final String pinCode;
  final bool friendsOnly;
  final int slowModeSeconds;
  final List<String> blockedWords;
  final List<String> adminIds;
  final List<String> bannedIds;
  final List<String> micQueueIds;
  final List<VoiceLoungeSeat> seats;
  final List<VoiceLoungeChatMsg> messages;
  final List<VoiceLoungeRedPacket> redPackets;
  final int treasureProgress;
  final String bgmTitle;
  final bool bgmPlaying;
  final double bgmVolume;
  final String voiceEffect;
  final VoiceLoungePk? pk;
  final List<VoiceLoungeEvent> scheduledEvents;
  final List<String> fanClubMembers;
  final Map<String, String> cpPairs;
  final String familyName;
  final int familyPoints;

  VoiceLounge copyWith({
    String? title,
    List<Contact>? speakers,
    bool? isJoined,
    String? category,
    int? listenerCount,
    String? hostId,
    String? hostName,
    String? notice,
    int? seatCount,
    int? roomLevel,
    int? roomXp,
    String? themeId,
    String? customWallpaperPath,
    String? pinCode,
    bool? friendsOnly,
    int? slowModeSeconds,
    List<String>? blockedWords,
    List<String>? adminIds,
    List<String>? bannedIds,
    List<String>? micQueueIds,
    List<VoiceLoungeSeat>? seats,
    List<VoiceLoungeChatMsg>? messages,
    List<VoiceLoungeRedPacket>? redPackets,
    int? treasureProgress,
    String? bgmTitle,
    bool? bgmPlaying,
    double? bgmVolume,
    String? voiceEffect,
    VoiceLoungePk? pk,
    bool clearPk = false,
    List<VoiceLoungeEvent>? scheduledEvents,
    List<String>? fanClubMembers,
    Map<String, String>? cpPairs,
    String? familyName,
    int? familyPoints,
  }) {
    return VoiceLounge(
      id: id,
      title: title ?? this.title,
      speakers: speakers ?? this.speakers,
      listenerCount: listenerCount ?? this.listenerCount,
      isJoined: isJoined ?? this.isJoined,
      category: category ?? this.category,
      hostId: hostId ?? this.hostId,
      hostName: hostName ?? this.hostName,
      notice: notice ?? this.notice,
      seatCount: seatCount ?? this.seatCount,
      roomLevel: roomLevel ?? this.roomLevel,
      roomXp: roomXp ?? this.roomXp,
      themeId: themeId ?? this.themeId,
      customWallpaperPath: customWallpaperPath ?? this.customWallpaperPath,
      pinCode: pinCode ?? this.pinCode,
      friendsOnly: friendsOnly ?? this.friendsOnly,
      slowModeSeconds: slowModeSeconds ?? this.slowModeSeconds,
      blockedWords: blockedWords ?? this.blockedWords,
      adminIds: adminIds ?? this.adminIds,
      bannedIds: bannedIds ?? this.bannedIds,
      micQueueIds: micQueueIds ?? this.micQueueIds,
      seats: seats ?? this.seats,
      messages: messages ?? this.messages,
      redPackets: redPackets ?? this.redPackets,
      treasureProgress: treasureProgress ?? this.treasureProgress,
      bgmTitle: bgmTitle ?? this.bgmTitle,
      bgmPlaying: bgmPlaying ?? this.bgmPlaying,
      bgmVolume: bgmVolume ?? this.bgmVolume,
      voiceEffect: voiceEffect ?? this.voiceEffect,
      pk: clearPk ? null : (pk ?? this.pk),
      scheduledEvents: scheduledEvents ?? this.scheduledEvents,
      fanClubMembers: fanClubMembers ?? this.fanClubMembers,
      cpPairs: cpPairs ?? this.cpPairs,
      familyName: familyName ?? this.familyName,
      familyPoints: familyPoints ?? this.familyPoints,
    );
  }
}

@immutable
class ServerGroupInfo {
  const ServerGroupInfo({
    required this.id,
    required this.name,
    required this.description,
    required this.isPublic,
    required this.creatorId,
    required this.memberIds,
    required this.memberCount,
  });

  factory ServerGroupInfo.fromJson(Map<String, dynamic> json) {
    return ServerGroupInfo(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Group',
      description: json['description'] as String? ?? '',
      isPublic: json['isPublic'] == true,
      creatorId: json['creatorId'] as String? ?? '',
      memberIds: (json['memberIds'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(),
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 1,
    );
  }

  final String id;
  final String name;
  final String description;
  final bool isPublic;
  final String creatorId;
  final List<String> memberIds;
  final int memberCount;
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
    this.coins = 500,
    this.xp = 0,
    this.level = 0,
    this.isVerified = false,
    this.verifiedTier = '',
    this.isAdmin = false,
    this.liveIdVerified = false,
    this.liveProfileReady = false,
    this.liveDisplayName = '',
    this.liveUsername = '',
    this.liveAvatarUrl = '',
    this.liveEmail = '',
    this.livePhone = '',
    this.liveRegion = 'Qatar',
    this.liveBio = '',
    this.friendsCount = 0,
    this.followersCount = 0,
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
      coins: (json['coins'] as num?)?.toInt() ?? 500,
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      level: (json['level'] as num?)?.toInt() ?? 0,
      isVerified: json['isVerified'] == true,
      verifiedTier: json['verifiedTier'] as String? ?? '',
      isAdmin: json['isAdmin'] == true,
      liveIdVerified: json['liveIdVerified'] == true,
      liveProfileReady: json['liveProfileReady'] == true,
      liveDisplayName: json['liveDisplayName'] as String? ?? '',
      liveUsername: json['liveUsername'] as String? ?? '',
      liveAvatarUrl: json['liveAvatarUrl'] as String? ?? '',
      liveEmail: json['liveEmail'] as String? ?? '',
      livePhone: json['livePhone'] as String? ?? '',
      liveRegion: json['liveRegion'] as String? ?? 'Qatar',
      liveBio: json['liveBio'] as String? ?? '',
      friendsCount: (json['friendsCount'] as num?)?.toInt() ?? 0,
      followersCount: (json['followersCount'] as num?)?.toInt() ?? 0,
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
  final int coins;
  final int xp;
  final int level;
  final bool isVerified;
  final String verifiedTier;
  final bool isAdmin;
  final bool liveIdVerified;
  final bool liveProfileReady;
  final String liveDisplayName;
  final String liveUsername;
  final String liveAvatarUrl;
  final String liveEmail;
  final String livePhone;
  final String liveRegion;
  final String liveBio;
  final int friendsCount;
  final int followersCount;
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

@immutable
class LiveSeat {
  const LiveSeat({
    required this.index,
    this.user,
    this.locked = false,
    this.muted = false,
    this.hostMuted = false,
    this.videoOn = false,
  });

  final int index;
  final UserAccount? user;
  final bool locked;
  final bool muted;
  final bool hostMuted;
  final bool videoOn;

  factory LiveSeat.fromJson(Map<String, dynamic> json) {
    final dynamic rawUser = json['user'];
    return LiveSeat(
      index: (json['index'] as num?)?.toInt() ?? 0,
      user: rawUser is Map<String, dynamic>
          ? UserAccount.fromJson(rawUser)
          : null,
      locked: json['locked'] == true,
      muted: json['muted'] == true,
      hostMuted: json['hostMuted'] == true,
      videoOn: json['videoOn'] == true,
    );
  }
}

@immutable
class LivePkState {
  const LivePkState({
    this.active = false,
    this.leftName = 'Host',
    this.rightName = 'Challenger',
    this.leftScore = 0,
    this.rightScore = 0,
    this.endsAtMs = 0,
  });

  final bool active;
  final String leftName;
  final String rightName;
  final int leftScore;
  final int rightScore;
  final int endsAtMs;

  factory LivePkState.fromJson(Map<String, dynamic> json) {
    return LivePkState(
      active: json['active'] == true,
      leftName: json['leftName'] as String? ?? 'Host',
      rightName: json['rightName'] as String? ?? 'Challenger',
      leftScore: (json['leftScore'] as num?)?.toInt() ?? 0,
      rightScore: (json['rightScore'] as num?)?.toInt() ?? 0,
      endsAtMs: (json['endsAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class LiveChatMessage {
  const LiveChatMessage({
    required this.id,
    required this.senderName,
    required this.text,
    required this.createdAt,
    this.senderId,
  });

  final String id;
  final String? senderId;
  final String senderName;
  final String text;
  final String createdAt;

  factory LiveChatMessage.fromJson(Map<String, dynamic> json) {
    return LiveChatMessage(
      id: json['id'] as String? ?? '',
      senderId: json['senderId'] as String?,
      senderName: json['senderName'] as String? ?? 'Guest',
      text: json['text'] as String? ?? '',
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

@immutable
class LiveGiftEvent {
  const LiveGiftEvent({
    required this.id,
    required this.senderName,
    required this.giftName,
    required this.emoji,
    required this.points,
    required this.side,
    this.recipientId = '',
    this.recipientName = '',
  });

  final String id;
  final String senderName;
  final String giftName;
  final String emoji;
  final int points;
  final String side;
  final String recipientId;
  final String recipientName;

  factory LiveGiftEvent.fromJson(Map<String, dynamic> json) {
    return LiveGiftEvent(
      id: json['id'] as String? ?? '',
      senderName: json['senderName'] as String? ?? 'Guest',
      giftName: json['giftName'] as String? ?? 'Calyx Lotus',
      emoji: json['emoji'] as String? ?? '🪷',
      points: (json['points'] as num?)?.toInt() ?? 10,
      side: json['side'] as String? ?? 'left',
      recipientId: json['recipientId'] as String? ?? '',
      recipientName: json['recipientName'] as String? ?? '',
    );
  }
}

@immutable
class LiveReactionEvent {
  const LiveReactionEvent({
    required this.senderName,
    required this.emoji,
    required this.label,
  });

  final String senderName;
  final String emoji;
  final String label;
}

@immutable
class LiveGoalItem {
  const LiveGoalItem({
    required this.giftName,
    required this.emoji,
    required this.target,
    this.current = 0,
  });

  final String giftName;
  final String emoji;
  final int target;
  final int current;

  double get progress => target <= 0 ? 0.0 : (current / target).clamp(0.0, 1.0);
  int get percent => (progress * 100).floor();

  Map<String, dynamic> toJson() => <String, dynamic>{
    'giftName': giftName,
    'emoji': emoji,
    'target': target,
    'current': current,
  };

  factory LiveGoalItem.fromJson(Map<String, dynamic> json) {
    return LiveGoalItem(
      giftName: json['giftName'] as String? ?? 'Pink Rose',
      emoji: json['emoji'] as String? ?? '🌷',
      target: (json['target'] as num?)?.toInt() ?? 10,
      current: (json['current'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class LiveRoom {
  const LiveRoom({
    required this.id,
    required this.title,
    required this.hostId,
    required this.hostName,
    required this.mode,
    required this.layout,
    this.bigScreenUserId,
    this.seats = const <LiveSeat>[],
    this.listeners = const <UserAccount>[],
    this.handRaised = const <UserAccount>[],
    this.blockedIds = const <String>[],
    this.blockedUsers = const <UserAccount>[],
    this.moderatorIds = const <String>[],
    this.pk = const LivePkState(),
    this.messages = const <LiveChatMessage>[],
    this.likes = 0,
    this.coinsEarned = 0,
    this.goals = const <LiveGoalItem>[],
  });

  final String id;
  final String title;
  final String hostId;
  final String hostName;
  final String mode;
  final String layout;
  final String? bigScreenUserId;
  final List<LiveSeat> seats;
  final List<UserAccount> listeners;
  final List<UserAccount> handRaised;
  final List<String> blockedIds;
  final List<UserAccount> blockedUsers;
  final List<String> moderatorIds;
  final LivePkState pk;
  final List<LiveChatMessage> messages;
  final int likes;
  final int coinsEarned;
  final List<LiveGoalItem> goals;

  int get participantCount =>
      seats.where((LiveSeat s) => s.user != null).length + listeners.length;

  factory LiveRoom.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawSeats =
        json['seats'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawListeners =
        json['listeners'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawHands =
        json['handRaised'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawBlockedIds =
        json['blockedIds'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawBlockedUsers =
        json['blockedUsers'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawModeratorIds =
        json['moderatorIds'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawMsgs =
        json['messages'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawGoals =
        json['goals'] as List<dynamic>? ?? <dynamic>[];
    return LiveRoom(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Live Room',
      hostId: json['hostId'] as String? ?? '',
      hostName: json['hostName'] as String? ?? 'Host',
      mode: json['mode'] as String? ?? 'voice',
      layout: json['layout'] as String? ?? 'nine_seat',
      bigScreenUserId: json['bigScreenUserId'] as String?,
      seats: rawSeats
          .whereType<Map<String, dynamic>>()
          .map(LiveSeat.fromJson)
          .toList(),
      listeners: rawListeners
          .whereType<Map<String, dynamic>>()
          .map(UserAccount.fromJson)
          .toList(),
      handRaised: rawHands
          .whereType<Map<String, dynamic>>()
          .map(UserAccount.fromJson)
          .toList(),
      blockedIds: rawBlockedIds.whereType<String>().toList(),
      blockedUsers: rawBlockedUsers
          .whereType<Map<String, dynamic>>()
          .map(UserAccount.fromJson)
          .toList(),
      moderatorIds: rawModeratorIds.whereType<String>().toList(),
      pk: json['pk'] is Map<String, dynamic>
          ? LivePkState.fromJson(json['pk'] as Map<String, dynamic>)
          : const LivePkState(),
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(LiveChatMessage.fromJson)
          .toList(),
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      coinsEarned: (json['coinsEarned'] as num?)?.toInt() ?? 0,
      goals: rawGoals
          .whereType<Map<String, dynamic>>()
          .map(LiveGoalItem.fromJson)
          .toList(),
    );
  }
}

@immutable
class WalletRechargeRequest {
  const WalletRechargeRequest({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userHandle,
    required this.coins,
    required this.bonus,
    required this.currency,
    required this.localPrice,
    required this.paymentMethod,
    required this.reference,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String userHandle;
  final int coins;
  final int bonus;
  final String currency;
  final String localPrice;
  final String paymentMethod;
  final String reference;
  final String status;
  final String createdAt;

  factory WalletRechargeRequest.fromJson(Map<String, dynamic> json) {
    return WalletRechargeRequest(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? 'User',
      userHandle: json['userHandle'] as String? ?? '',
      coins: (json['coins'] as num?)?.toInt() ?? 0,
      bonus: (json['bonus'] as num?)?.toInt() ?? 0,
      currency: json['currency'] as String? ?? 'USD',
      localPrice: json['localPrice'] as String? ?? '\$0.00',
      paymentMethod: json['paymentMethod'] as String? ?? 'Card',
      reference: json['reference'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

@immutable
class LiveShortVideo {
  const LiveShortVideo({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userHandle,
    required this.userAvatarUrl,
    required this.title,
    required this.videoUrl,
    required this.likesCount,
    required this.viewsCount,
    required this.likedByMe,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String userName;
  final String userHandle;
  final String userAvatarUrl;
  final String title;
  final String videoUrl;
  final int likesCount;
  final int viewsCount;
  final bool likedByMe;
  final String createdAt;

  factory LiveShortVideo.fromJson(Map<String, dynamic> json) {
    return LiveShortVideo(
      id: json['id'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      userName: json['userName'] as String? ?? 'Creator',
      userHandle: json['userHandle'] as String? ?? '@creator',
      userAvatarUrl: json['userAvatarUrl'] as String? ?? '',
      title: json['title'] as String? ?? 'Calyx Short',
      videoUrl: json['videoUrl'] as String? ?? '',
      likesCount: (json['likesCount'] as num?)?.toInt() ?? 0,
      viewsCount: (json['viewsCount'] as num?)?.toInt() ?? 0,
      likedByMe: json['likedByMe'] == true,
      createdAt: json['createdAt'] as String? ?? '',
    );
  }
}

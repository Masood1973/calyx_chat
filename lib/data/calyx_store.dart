import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' show RTCVideoRenderer;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/calyx_models.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/lounge_audio_service.dart';
import '../services/sound_service.dart';

enum AppSection { home, chats, calls, channels, files, settings, profile }

@immutable
class IncomingCall {
  const IncomingCall({
    required this.callId,
    required this.caller,
    required this.isVideo,
    required this.offerSdp,
    this.isTransfer = false,
  });

  final String callId;
  final Contact caller;
  final bool isVideo;
  final Map<String, dynamic> offerSdp;
  final bool isTransfer;
}

class CalyxStore extends ChangeNotifier {
  CalyxStore({
    AuthService? authService,
    ChatService? chatService,
    this.isLiveStandalone = false,
  }) : _authService = authService ?? AuthService(),
       _chatService = chatService ?? ChatService() {
    _seedInitialData();
  }

  final bool isLiveStandalone;

  static const String _tokenStorageKey = 'calyx_auth_token';
  static const String _liveTokenStorageKey = 'calyx_live_auth_token';
  String get _activeTokenStorageKey =>
      isLiveStandalone ? _liveTokenStorageKey : _tokenStorageKey;
  static const String _appLockEnabledKey = 'calyx_app_lock_enabled';
  static const String _appLockPinKey = 'calyx_app_lock_pin';
  static const String _appLockTimeoutKey = 'calyx_app_lock_timeout_sec';

  final AuthService _authService;
  final ChatService _chatService;
  final StreamController<Map<String, dynamic>> _callSignalController =
      StreamController<Map<String, dynamic>>.broadcast();

  ThemeMode _themeMode = ThemeMode.dark;
  bool _hasCompletedOnboarding = false;
  bool _isRestoringSession = false;
  bool _isAuthLoading = false;
  String? _authError;
  String? _authToken;
  UserAccount? _currentUser;
  Set<String> _onlineUserIds = <String>{};
  final Map<String, bool> _typingConversations = <String, bool>{};
  IncomingCall? _incomingCall;

  AppSection _activeSection = AppSection.home;
  String _selectedConversationId = 'conv_elena';
  String _searchQuery = '';
  bool _showRightInspector = true;
  bool _isMiniCallMuted = false;
  bool _isMiniCallVideoOn = true;
  bool _isMiniCallActive = false;

  SecuritySettings _security = const SecuritySettings();
  late List<Contact> _contacts;
  late List<Conversation> _conversations;
  late List<CommunityChannel> _channels;
  late VoiceLounge _voiceLounge;
  late List<CallRecord> _callRecords;
  late List<SharedMediaItem> _sharedMedia;
  final List<ScheduledCall> _scheduledCalls = <ScheduledCall>[];
  final List<CallLinkInfo> _callLinks = <CallLinkInfo>[];
  bool _silenceUnknownCallers = false;
  bool _protectCallIp = true;
  String _userPresenceStatus = 'Available';
  bool _pushNotifications = true;
  final List<String> _openChatTabIds = <String>[];
  bool _appLockEnabled = false;
  String _appLockPin = '';
  int _appLockTimeoutSeconds = 0;
  bool _isAppLocked = false;
  DateTime? _backgroundedAt;
  bool _pendingTwoStep = false;

  ThemeMode get themeMode => _themeMode;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get isRestoringSession => _isRestoringSession;
  bool get isAuthLoading => _isAuthLoading;
  String? get authError => _authError;
  String? get authToken => _authToken;
  UserAccount? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null && _authToken != null;
  String get currentUserAvatar => _currentUser != null
      ? _resolveAvatarFor(_currentUser!)
      : 'assets/avatars/you.jpg';
  Timer? _incomingRingTimer;

  IncomingCall? get incomingCall => _incomingCall;
  Stream<Map<String, dynamic>> get callSignals => _callSignalController.stream;

  void sendCallSignal(Map<String, dynamic> payload) {
    _chatService.sendCallSignal(payload);
  }

  bool _inActiveCall = false;

  void setInActiveCall(bool active) {
    _inActiveCall = active;
    if (active) {
      _backgroundedAt = null;
    }
  }

  void clearIncomingCall({bool accepted = false}) {
    _incomingRingTimer?.cancel();
    _incomingRingTimer = null;
    SoundService.instance.stopRingtone();
    final IncomingCall? call = _incomingCall;
    if (call != null) {
      if (accepted) {
        _inActiveCall = true;
        _isAppLocked = false;
        _backgroundedAt = null;
        logCall(call.caller, isVideo: call.isVideo, isIncoming: true);
      }
      _incomingCall = null;
      notifyListeners();
    }
  }

  void rejectIncomingCall() {
    _incomingRingTimer?.cancel();
    _incomingRingTimer = null;
    SoundService.instance.stopRingtone();
    final IncomingCall? call = _incomingCall;
    if (call == null) return;
    sendCallSignal(<String, dynamic>{
      'type': 'call_end',
      'toUserId': call.caller.id,
      'callId': call.callId,
      'reason': 'rejected',
    });
    logCall(
      call.caller,
      isVideo: call.isVideo,
      isIncoming: true,
      isRejected: true,
    );
    _incomingCall = null;
    notifyListeners();
  }

  bool isUserOnline(String userId) => _onlineUserIds.contains(userId);
  bool isTypingIn(String conversationId) =>
      _typingConversations[conversationId] ?? false;

  void sendTyping(String conversationId, bool isTyping) {
    if (_authToken != null && conversationId.startsWith('dm_')) {
      _chatService.sendTyping(conversationId, isTyping);
    }
  }

  AppSection get activeSection => _activeSection;
  String get selectedConversationId => _selectedConversationId;
  String get searchQuery => _searchQuery;
  bool get showRightInspector => _showRightInspector;
  bool get isMiniCallMuted => _isMiniCallMuted;
  bool get isMiniCallVideoOn => _isMiniCallVideoOn;
  bool get isMiniCallActive => _isMiniCallActive;
  SecuritySettings get security => _security;

  List<Contact> get contacts => List.unmodifiable(_contacts);
  List<Conversation> get conversations => List.unmodifiable(_conversations);
  List<CommunityChannel> get channels => List.unmodifiable(_channels);
  VoiceLounge get voiceLounge => _voiceLounge;
  List<CallRecord> get callRecords => List.unmodifiable(_callRecords);
  List<SharedMediaItem> get sharedMedia => List.unmodifiable(_sharedMedia);
  List<ScheduledCall> get scheduledCalls => List.unmodifiable(_scheduledCalls);
  List<CallLinkInfo> get callLinks => List.unmodifiable(_callLinks);
  bool get silenceUnknownCallers => _silenceUnknownCallers;
  bool get protectCallIp => _protectCallIp;
  String get userPresenceStatus => _userPresenceStatus;
  bool get pushNotifications => _pushNotifications;
  List<String> get openChatTabIds => _openChatTabIds
      .where((String id) => _conversations.any((c) => c.id == id))
      .toList(growable: false);

  bool get isAppLockEnabled => _appLockEnabled && _appLockPin.length == 4;
  bool get hasAppLockPin => _appLockPin.length == 4;
  bool get isAppLocked => _isAppLocked && isAppLockEnabled;
  bool get pendingTwoStep => _pendingTwoStep;

  void clearPendingTwoStep() {
    if (_pendingTwoStep) {
      _pendingTwoStep = false;
      notifyListeners();
    }
  }

  int get appLockTimeoutSeconds => _appLockTimeoutSeconds;
  String get appLockTimeoutLabel => _appLockTimeoutSeconds == 0
      ? 'Immediately'
      : (_appLockTimeoutSeconds == 60 ? '1 Minute' : '5 Minutes');

  Future<void> enableAppLock(String pin) async {
    final String clean = pin.trim();
    if (clean.length != 4) return;
    _appLockPin = clean;
    _appLockEnabled = true;
    _isAppLocked = false;
    _security = _security.copyWith(biometricAppLock: true);
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_appLockPinKey, clean);
      await prefs.setBool(_appLockEnabledKey, true);
    } catch (_) {}
  }

  Future<void> disableAppLock() async {
    _appLockEnabled = false;
    _isAppLocked = false;
    _security = _security.copyWith(biometricAppLock: false);
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_appLockEnabledKey, false);
    } catch (_) {}
  }

  Future<void> setAppLockTimeout(int seconds) async {
    _appLockTimeoutSeconds = seconds;
    notifyListeners();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_appLockTimeoutKey, seconds);
    } catch (_) {}
  }

  bool verifyAppPin(String pin) {
    if (pin == _appLockPin) {
      _isAppLocked = false;
      notifyListeners();
      return true;
    }
    return false;
  }

  void unlockWithBiometrics() {
    _isAppLocked = false;
    notifyListeners();
  }

  void lockAppNow() {
    if (isAppLockEnabled) {
      _isAppLocked = true;
      notifyListeners();
    }
  }

  void handleAppLifecycleState(AppLifecycleState state) {
    if (!isAppLockEnabled || !_hasCompletedOnboarding) return;
    if (_inActiveCall || _incomingCall != null) {
      _backgroundedAt = null;
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      if (_backgroundedAt != null) {
        final int elapsed = DateTime.now()
            .difference(_backgroundedAt!)
            .inSeconds;
        if (elapsed >= _appLockTimeoutSeconds) {
          _isAppLocked = true;
          notifyListeners();
        }
      }
      _backgroundedAt = null;
    }
  }

  void setUserPresenceStatus(String status) {
    _userPresenceStatus = status;
    notifyListeners();
  }

  void setPushNotifications(bool enabled) {
    _pushNotifications = enabled;
    notifyListeners();
  }

  List<Contact> get favoriteContacts =>
      _contacts.where((c) => c.isFavorite).toList();

  int get totalUnreadChats =>
      _conversations.fold<int>(0, (sum, c) => sum + c.unreadCount);

  int get blockedContactsCount => _contacts.where((c) => c.blocked).length;

  Conversation get selectedConversation {
    if (_conversations.isEmpty) {
      return const Conversation(
        id: 'empty',
        contact: Contact(
          id: 'empty',
          name: 'CalyxChat',
          handle: '@calyx',
          phone: '',
          bio: 'End-to-end encrypted messaging',
          statusText: 'Select or start a chat',
          avatarAsset: 'assets/avatars/elena.jpg',
        ),
        messages: <ChatMessage>[],
        lastTime: '',
      );
    }
    return _conversations.firstWhere(
      (c) => c.id == _selectedConversationId,
      orElse: () => _conversations.first,
    );
  }

  List<Conversation> get filteredConversations {
    final String q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _conversations;
    return _conversations.where((c) {
      return c.contact.name.toLowerCase().contains(q) ||
          c.contact.handle.toLowerCase().contains(q) ||
          c.lastMessagePreview.toLowerCase().contains(q);
    }).toList();
  }

  List<CommunityChannel> filteredChannels(String query) {
    final String q = query.trim().toLowerCase();
    if (q.isEmpty) return _channels;
    return _channels.where((ch) {
      return ch.slug.toLowerCase().contains(q) ||
          ch.subtitle.toLowerCase().contains(q) ||
          ch.lastMessage.toLowerCase().contains(q);
    }).toList();
  }

  void toggleThemeMode() {
    _themeMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    notifyListeners();
  }

  void completeOnboarding() {
    _hasCompletedOnboarding = true;
    notifyListeners();
  }

  void openOnboarding() {
    _hasCompletedOnboarding = false;
    notifyListeners();
  }

  void clearAuthError() {
    if (_authError != null) {
      _authError = null;
      notifyListeners();
    }
  }

  String get serverUrl => ApiConfig.baseUrl;

  Future<void> setServerUrl(String url) async {
    await ApiConfig.setServerUrl(url);
    _authError = null;
    notifyListeners();
    if (_authToken != null) {
      await _syncChatsAndConnectWs();
      notifyListeners();
    }
  }

  Future<void> restoreSession() async {
    _isRestoringSession = true;
    notifyListeners();
    try {
      await ApiConfig.loadFromPrefs();
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      _appLockEnabled = prefs.getBool(_appLockEnabledKey) ?? false;
      _appLockPin = prefs.getString(_appLockPinKey) ?? '';
      _appLockTimeoutSeconds = prefs.getInt(_appLockTimeoutKey) ?? 0;
      _security = _security.copyWith(biometricAppLock: isAppLockEnabled);
      final String? savedToken = prefs.getString(_activeTokenStorageKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        final UserAccount user = await _authService.fetchMe(savedToken);
        _authToken = savedToken;
        _currentUser = user;
        _hasCompletedOnboarding = true;
        _security = _security.copyWith(
          twoStepVerification: user.twoStepEnabled,
        );
        if (isAppLockEnabled) {
          _isAppLocked = true;
        }
        await _syncChatsAndConnectWs();
      }
    } catch (_) {
      // Token invalid or server offline; stay on welcome/login screen
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.remove(_activeTokenStorageKey);
      } catch (_) {}
      _authToken = null;
      _currentUser = null;
    } finally {
      _isRestoringSession = false;
      notifyListeners();
    }
  }

  Future<Map<String, String>?> requestLiveSignupOtp({
    required String phone,
    required String email,
    String? cnic,
  }) async {
    _authError = null;
    notifyListeners();
    try {
      return await _authService.requestLiveSignupOtp(
        phone: phone,
        email: email,
        cnic: cnic,
      );
    } on AuthException catch (e) {
      _authError = e.message;
      notifyListeners();
      return null;
    } catch (e) {
      _authError = 'Failed to generate OTP: $e';
      notifyListeners();
      return null;
    }
  }

  Future<bool> signUp({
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
    _isAuthLoading = true;
    _authError = null;
    _pendingTwoStep = false;
    notifyListeners();
    try {
      final AuthResult result = await _authService.signUp(
        name: name,
        phone: phone,
        email: email,
        password: password,
        isLiveSignup: isLiveSignup,
        dob: dob,
        region: region,
        cnic: cnic,
        mobileOtp: mobileOtp,
        emailOtp: emailOtp,
        liveUsername: liveUsername,
      );
      _authToken = result.token;
      _currentUser = result.user;
      _hasCompletedOnboarding = true;
      _security = _security.copyWith(
        twoStepVerification: result.user.twoStepEnabled,
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeTokenStorageKey, result.token);
      await _syncChatsAndConnectWs();
      return true;
    } on AuthException catch (e) {
      _authError = e.message;
      return false;
    } catch (e) {
      _authError = 'Sign up failed: $e';
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String phone,
    required String password,
    String? twoStepPin,
  }) async {
    _isAuthLoading = true;
    _authError = null;
    notifyListeners();
    try {
      final AuthResult result = await _authService.login(
        phone: phone,
        password: password,
        twoStepPin: twoStepPin,
      );
      _authToken = result.token;
      _currentUser = result.user;
      _hasCompletedOnboarding = true;
      _pendingTwoStep = false;
      _security = _security.copyWith(
        twoStepVerification: result.user.twoStepEnabled,
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeTokenStorageKey, result.token);
      await _syncChatsAndConnectWs();
      return true;
    } on AuthException catch (e) {
      if (e.requiresTwoStep) {
        _pendingTwoStep = true;
      }
      _authError = e.message;
      return false;
    } catch (e) {
      _authError = 'Login failed: $e';
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<String?> requestOtp(String phone) async {
    _authError = null;
    notifyListeners();
    try {
      return await _authService.requestOtp(phone);
    } on AuthException catch (e) {
      _authError = e.message;
      notifyListeners();
      return null;
    } catch (e) {
      _authError = 'Failed to generate OTP: $e';
      notifyListeners();
      return null;
    }
  }

  Future<bool> loginWithOtp({
    required String phone,
    required String otp,
    String? twoStepPin,
  }) async {
    _isAuthLoading = true;
    _authError = null;
    notifyListeners();
    try {
      final AuthResult result = await _authService.verifyOtpLogin(
        phone: phone,
        otp: otp,
        twoStepPin: twoStepPin,
      );
      _authToken = result.token;
      _currentUser = result.user;
      _hasCompletedOnboarding = true;
      _pendingTwoStep = false;
      _security = _security.copyWith(
        twoStepVerification: result.user.twoStepEnabled,
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeTokenStorageKey, result.token);
      await _syncChatsAndConnectWs();
      return true;
    } on AuthException catch (e) {
      if (e.requiresTwoStep) {
        _pendingTwoStep = true;
      }
      _authError = e.message;
      return false;
    } catch (e) {
      _authError = 'OTP login failed: $e';
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<String?> setTwoStepVerification({
    required bool enabled,
    String? pin,
    String? currentPin,
  }) async {
    final String? token = _authToken;
    if (token == null) {
      _security = _security.copyWith(twoStepVerification: enabled);
      notifyListeners();
      return null;
    }
    try {
      final UserAccount updated = await _authService.updateTwoStep(
        token,
        enabled: enabled,
        pin: pin,
        currentPin: currentPin,
      );
      _currentUser = updated;
      _security = _security.copyWith(
        twoStepVerification: updated.twoStepEnabled,
      );
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Failed to update Two-Step Verification: $e';
    }
  }

  Future<bool> deleteAccount() async {
    final String? token = _authToken;
    if (token == null || token.isEmpty) return false;
    _isAuthLoading = true;
    _authError = null;
    notifyListeners();
    try {
      _chatService.disconnectWebSocket();
      await _authService.deleteMe(token);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeTokenStorageKey);
      _authToken = null;
      _currentUser = null;
      _onlineUserIds = <String>{};
      _typingConversations.clear();
      _openChatTabIds.clear();
      _hasCompletedOnboarding = false;
      _activeSection = AppSection.chats;
      _seedInitialData();
      _selectedConversationId = _conversations.isNotEmpty
          ? _conversations.first.id
          : '1';
      return true;
    } on AuthException catch (e) {
      _authError = e.message;
      return false;
    } catch (e) {
      _authError = 'Failed to delete account: $e';
      return false;
    } finally {
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final String? token = _authToken;
    _isAuthLoading = true;
    notifyListeners();
    try {
      _chatService.disconnectWebSocket();
      if (token != null) {
        await _authService.logout(token);
      }
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeTokenStorageKey);
    } catch (_) {
      // Always clear local session
    } finally {
      _authToken = null;
      _currentUser = null;
      _authError = null;
      _onlineUserIds = <String>{};
      _typingConversations.clear();
      _openChatTabIds.clear();
      _hasCompletedOnboarding = false;
      _activeSection = AppSection.chats;
      _seedInitialData();
      _selectedConversationId = _conversations.isNotEmpty
          ? _conversations.first.id
          : '';
      _isAuthLoading = false;
      notifyListeners();
    }
  }

  Future<List<UserAccount>> searchRegisteredUsers(String query) async {
    final String? token = _authToken;
    if (token == null) return <UserAccount>[];
    return _chatService.searchUsers(token, query: query);
  }

  Future<void> startChatWithUser(UserAccount peer) async {
    final String? token = _authToken;
    if (token == null) return;
    final ServerConversation sc = await _chatService.startConversation(
      token,
      peer.id,
    );
    _upsertServerConversation(sc, moveToTop: true, incrementUnread: false);
    if (!_openChatTabIds.contains(sc.id)) {
      _openChatTabIds.add(sc.id);
    }
    _selectedConversationId = sc.id;
    _activeSection = AppSection.chats;
    notifyListeners();
  }

  Future<void> _syncChatsAndConnectWs() async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final List<ServerConversation> serverConvs = await _chatService
          .fetchConversations(token);
      // Remove all seeded demo data once authenticated
      _conversations.clear();
      _openChatTabIds.clear();
      _contacts.clear();
      _callRecords.clear();
      _sharedMedia.clear();
      _channels.clear();
      _voiceLounge = const VoiceLounge(
        id: 'lounge_main',
        title: 'Live Voice Lounge',
        speakers: <Contact>[],
        listenerCount: 0,
        isJoined: false,
      );

      _onlineUserIds = Set<String>.from(_chatService.lastOnlineUserIds);
      for (final ServerConversation sc in serverConvs.reversed) {
        _upsertServerConversation(sc, moveToTop: true, incrementUnread: false);
      }
      _selectedConversationId = '';

      final List<UserAccount> realUsers = await _chatService.searchUsers(token);
      if (_chatService.lastOnlineUserIds.isNotEmpty) {
        _onlineUserIds.addAll(_chatService.lastOnlineUserIds);
      }
      for (final UserAccount u in realUsers) {
        final bool online = _onlineUserIds.contains(u.id);
        _contacts.add(
          Contact(
            id: u.id,
            name: u.name,
            handle: u.handle,
            phone: u.email,
            bio: u.bio.isNotEmpty ? u.bio : 'CalyxChat Member',
            statusText: 'End-to-end encrypted direct chat',
            avatarAsset: _resolveAvatarFor(u),
            isOnline: online,
            isVerified: true,
            sharedMediaCount: 0,
            lastActiveLabel: online ? 'Online' : 'Offline',
          ),
        );
      }
      _applyPresence(_onlineUserIds, notify: false);

      final List<ServerChannel> serverChannels = await _chatService
          .fetchChannels(token);
      _channels = serverChannels.map(_mapServerChannel).toList();

      final ServerVoiceLounge serverLounge = await _chatService
          .fetchVoiceLounge(token);
      _applyServerVoiceLounge(serverLounge);

      final List<ServerVoiceLounge> allLounges = await _chatService
          .fetchVoiceLounges(token);
      _voiceLounges = allLounges.map(_parseServerVoiceLounge).toList();
      _serverGroups = await _chatService.fetchGroups(token);

      _liveRooms = await _chatService.fetchLiveRooms(token);
    } catch (_) {
      // Keep working offline with seeded threads if server call fails
    }

    _chatService.connectWebSocket(
      token,
      onNewMessage: (ServerConversation conv, ServerMessage msg) {
        final bool isFromOther = msg.senderId != _currentUser?.id;
        if (msg.senderId.isNotEmpty) {
          _onlineUserIds.add(msg.senderId);
        }
        final bool isViewing =
            _selectedConversationId == conv.id &&
            _activeSection == AppSection.chats;
        _typingConversations[conv.id] = false;
        _upsertServerConversation(
          conv,
          moveToTop: true,
          incrementUnread: isFromOther && !isViewing,
        );
        if (msg.senderId.isNotEmpty) {
          _applyPresence(_onlineUserIds, notify: false);
        }
        if (isFromOther) {
          SoundService.instance.playMessageReceived();
        }
        notifyListeners();
      },
      onChannelUpdated: (ServerChannel ch) {
        _upsertServerChannel(ch);
        notifyListeners();
      },
      onPresenceUpdated: (Set<String> onlineIds) {
        _applyPresence(onlineIds);
      },
      onTypingUpdated: (String convId, String userId, bool isTyping) {
        if (userId != _currentUser?.id) {
          if (userId.isNotEmpty && isTyping) {
            _onlineUserIds.add(userId);
            _applyPresence(_onlineUserIds, notify: false);
          }
          _typingConversations[convId] = isTyping;
          notifyListeners();
        }
      },
      onChatCleared: (String convId) {
        final int idx = _conversations.indexWhere((c) => c.id == convId);
        if (idx != -1) {
          _conversations[idx] = _conversations[idx].copyWith(
            messages: <ChatMessage>[],
            lastTime: '',
            unreadCount: 0,
          );
          notifyListeners();
        }
      },
      onMessageDeleted: (String convId, String msgId) {
        final int idx = _conversations.indexWhere((c) => c.id == convId);
        if (idx != -1) {
          final List<ChatMessage> msgs = List<ChatMessage>.from(
            _conversations[idx].messages,
          )..removeWhere((m) => m.id == msgId);
          _conversations[idx] = _conversations[idx].copyWith(
            messages: msgs,
            clearPinnedMessage: _conversations[idx].pinnedMessageId == msgId,
          );
          notifyListeners();
        }
      },
      onVoiceLoungeUpdated: (ServerVoiceLounge lounge) {
        _applyServerVoiceLounge(lounge);
        notifyListeners();
      },
      onLiveRoomsUpdated: (List<LiveRoom> rooms) {
        _applyLiveRoomsUpdate(rooms);
        notifyListeners();
      },
      onLiveRoomChat: (String roomId, LiveChatMessage msg) {
        _appendLiveRoomMessage(roomId, msg);
        notifyListeners();
      },
      onLiveRoomGift: (String roomId, LiveGiftEvent gift) {
        if (_activeLiveRoomId == roomId) {
          _lastLiveGift = gift;
          notifyListeners();
        }
      },
      onLiveRoomReaction: (String roomId, LiveReactionEvent reaction) {
        if (_activeLiveRoomId == roomId) {
          _lastLiveReaction = reaction;
          notifyListeners();
        }
      },
      onLiveRoomCameraRequest:
          (String roomId, String targetUserId, String hostName) {
            if (_activeLiveRoomId == roomId &&
                _currentUser?.id == targetUserId) {
              _pendingCameraRequestHost = hostName;
              notifyListeners();
            }
          },
      onChannelDeleted: (String channelId) {
        _channels.removeWhere((CommunityChannel ch) => ch.id == channelId);
        notifyListeners();
      },
      onVoiceLoungesUpdated: (List<ServerVoiceLounge> lounges) {
        _voiceLounges = lounges.map(_parseServerVoiceLounge).toList();
        final VoiceLounge? activeMatch = _voiceLounges
            .where((VoiceLounge l) => l.id == _voiceLounge.id)
            .cast<VoiceLounge?>()
            .firstOrNull;
        if (activeMatch != null) {
          _voiceLounge = activeMatch;
        }
        notifyListeners();
      },
      onGroupsUpdated: () {
        refreshServerGroups();
      },
      onUserUpdated: (UserAccount u) {
        if (u.id == _currentUser?.id) {
          _currentUser = u;
        }
        final String avatar = _resolveAvatarFor(u);
        _contacts = _contacts
            .map(
              (Contact c) => c.id == u.id
                  ? c.copyWith(
                      name: u.name,
                      handle: u.handle,
                      bio: u.bio.isNotEmpty ? u.bio : c.bio,
                      avatarAsset: avatar,
                    )
                  : c,
            )
            .toList();
        _conversations = _conversations
            .map(
              (Conversation conv) => conv.contact.id == u.id
                  ? conv.copyWith(
                      contact: conv.contact.copyWith(
                        name: u.name,
                        handle: u.handle,
                        bio: u.bio.isNotEmpty ? u.bio : conv.contact.bio,
                        avatarAsset: avatar,
                      ),
                    )
                  : conv,
            )
            .toList();
        _callRecords = _callRecords
            .map(
              (CallRecord r) => r.contact.id == u.id
                  ? CallRecord(
                      id: r.id,
                      contact: r.contact.copyWith(
                        name: u.name,
                        handle: u.handle,
                        bio: u.bio.isNotEmpty ? u.bio : r.contact.bio,
                        avatarAsset: avatar,
                      ),
                      timeLabel: r.timeLabel,
                      durationLabel: r.durationLabel,
                      isVideo: r.isVideo,
                      isIncoming: r.isIncoming,
                      isMissed: r.isMissed,
                      isRejected: r.isRejected,
                      isGroup: r.isGroup,
                    )
                  : r,
            )
            .toList();
        notifyListeners();
      },
      onCallSignal: (Map<String, dynamic> signal) {
        final String? type = signal['type'] as String?;
        if (type == 'call_transfer_offer') {
          final String callId = signal['callId'] as String? ?? '';
          final String peerId = signal['peerId'] as String? ?? '';
          final bool isVideo = signal['isVideo'] as bool? ?? false;
          final Contact? existing = _contacts
              .where((Contact c) => c.id == peerId)
              .firstOrNull;
          final String peerName =
              (signal['peerName'] as String?)?.isNotEmpty == true
              ? signal['peerName'] as String
              : (existing?.name ?? 'Calyx User');
          final String peerHandle =
              (signal['peerHandle'] as String?)?.isNotEmpty == true
              ? signal['peerHandle'] as String
              : (existing?.handle ?? '@calyx.user');
          final String peerAvatar =
              (signal['peerAvatar'] as String?)?.isNotEmpty == true
              ? signal['peerAvatar'] as String
              : (existing?.avatarAsset ?? 'assets/branding/app_icon_light.png');
          final Contact peer = Contact(
            id: peerId,
            name: peerName,
            handle: peerHandle,
            phone: existing?.phone ?? '',
            bio: existing?.bio ?? 'CalyxChat Member',
            statusText: 'Call Transfer',
            avatarAsset: peerAvatar,
            isOnline: true,
            isVerified: true,
            lastActiveLabel: 'Online',
          );
          _incomingCall = IncomingCall(
            callId: callId,
            caller: peer,
            isVideo: isVideo,
            offerSdp: const <String, dynamic>{},
            isTransfer: true,
          );
          notifyListeners();
          _callSignalController.add(signal);
          return;
        }
        if (type == 'call_offer' &&
            signal['isTransfer'] == true &&
            _inActiveCall) {
          _callSignalController.add(signal);
          return;
        }
        if (type == 'call_offer') {
          final Map<String, dynamic>? fromUser =
              signal['fromUser'] as Map<String, dynamic>?;
          final String fromId = signal['fromUserId'] as String? ?? '';
          final String callId = signal['callId'] as String? ?? '';
          final bool isVideo = signal['isVideo'] as bool? ?? false;
          final Map<String, dynamic> sdp =
              signal['sdp'] as Map<String, dynamic>? ?? <String, dynamic>{};
          final Contact? existing = _contacts
              .where((Contact c) => c.id == fromId)
              .firstOrNull;
          final UserAccount? peerAcc = fromUser != null
              ? UserAccount.fromJson(fromUser)
              : null;
          final String avatar =
              existing?.avatarAsset ??
              (peerAcc != null
                  ? _resolveAvatarFor(peerAcc)
                  : 'assets/branding/app_icon_light.png');
          final Contact caller = Contact(
            id: fromId,
            name: peerAcc?.name ?? existing?.name ?? 'Calyx User',
            handle: peerAcc?.handle ?? existing?.handle ?? '@calyx.user',
            phone: peerAcc?.email ?? existing?.phone ?? '',
            bio: existing?.bio ?? 'CalyxChat Member',
            statusText: 'Incoming call',
            avatarAsset: avatar,
            isOnline: true,
            isVerified: true,
            lastActiveLabel: 'Online',
          );
          _incomingCall = IncomingCall(
            callId: callId,
            caller: caller,
            isVideo: isVideo,
            offerSdp: sdp,
          );
          SoundService.instance.startIncomingRingtone();
          if (fromId.isNotEmpty && callId.isNotEmpty) {
            sendCallSignal(<String, dynamic>{
              'type': 'call_ringing',
              'toUserId': fromId,
              'callId': callId,
            });
          }
          _incomingRingTimer?.cancel();
          _incomingRingTimer = Timer(const Duration(seconds: 30), () {
            if (_incomingCall?.callId == callId) {
              SoundService.instance.stopRingtone();
              final IncomingCall missed = _incomingCall!;
              logCall(
                missed.caller,
                isVideo: missed.isVideo,
                isIncoming: true,
                isMissed: true,
              );
              _incomingCall = null;
              notifyListeners();
            }
          });
          notifyListeners();
        } else if (type == 'call_end' &&
            _incomingCall?.callId == signal['callId']) {
          _incomingRingTimer?.cancel();
          _incomingRingTimer = null;
          SoundService.instance.stopRingtone();
          final IncomingCall missed = _incomingCall!;
          logCall(
            missed.caller,
            isVideo: missed.isVideo,
            isIncoming: true,
            isMissed: true,
          );
          _incomingCall = null;
          notifyListeners();
        } else if (type == 'call_end' &&
            signal['reason'] == 'rejected' &&
            _callRecords.isNotEmpty) {
          final String? fromId = signal['fromUserId'] as String?;
          final int idx = _callRecords.indexWhere(
            (r) => !r.isIncoming && (fromId == null || r.contact.id == fromId),
          );
          if (idx != -1) {
            _callRecords[idx] = _callRecords[idx].copyWith(
              isRejected: true,
              durationLabel: 'Rejected',
            );
            notifyListeners();
          }
        }
        _callSignalController.add(signal);
      },
    );
  }

  Future<CommunityChannel?> createChannel({
    required String slug,
    required String subtitle,
  }) async {
    final String? token = _authToken;
    if (token == null) return null;
    final ServerChannel created = await _chatService.createChannel(
      token,
      slug: slug,
      subtitle: subtitle,
    );
    final CommunityChannel mapped = _mapServerChannel(created);
    _upsertServerChannel(created);
    notifyListeners();
    return mapped;
  }

  Future<void> renameChannel({
    required String channelId,
    required String slug,
    required String subtitle,
  }) async {
    final String? token = _authToken;
    if (token == null) return;
    final ServerChannel updated = await _chatService.renameChannel(
      token,
      channelId: channelId,
      slug: slug,
      subtitle: subtitle,
    );
    _upsertServerChannel(updated);
    notifyListeners();
  }

  void _upsertServerChannel(ServerChannel sc) {
    final CommunityChannel mapped = _mapServerChannel(sc);
    final int idx = _channels.indexWhere(
      (CommunityChannel c) => c.id == mapped.id,
    );
    if (idx != -1) {
      _channels[idx] = mapped;
    } else {
      _channels.insert(0, mapped);
    }
  }

  CommunityChannel _mapServerChannel(ServerChannel sc) {
    const List<String> avatars = <String>[
      'assets/avatars/elena.jpg',
      'assets/avatars/david.jpg',
      'assets/avatars/marcus.jpg',
      'assets/avatars/sasha.jpg',
    ];
    final List<ChatMessage> msgs = sc.messages.map((ServerMessage m) {
      final bool isMe = m.senderId == _currentUser?.id;
      final String avatar = isMe
          ? 'assets/avatars/you.jpg'
          : avatars[m.senderId.hashCode.abs() % avatars.length];
      return ChatMessage(
        id: m.id,
        senderName: isMe ? 'You' : m.senderName,
        senderAvatar: avatar,
        text: m.text,
        timestamp: m.timestamp,
        isMe: isMe,
      );
    }).toList();

    return CommunityChannel(
      id: sc.id,
      slug: sc.slug,
      subtitle: sc.subtitle,
      memberCountLabel: sc.memberCountLabel,
      lastSender: sc.lastSender,
      lastMessage: sc.lastMessage,
      isAnnouncement: sc.isAnnouncement,
      messages: msgs,
    );
  }

  void _upsertServerConversation(
    ServerConversation sc, {
    bool moveToTop = true,
    bool incrementUnread = false,
  }) {
    _conversations.removeWhere((c) => c.id == 'conv_${sc.peer.id}');
    final Conversation mapped = _mapServerConversation(sc);
    final int idx = _conversations.indexWhere((c) => c.id == mapped.id);
    if (idx != -1) {
      final Conversation prev = _conversations[idx];
      final int prevUnread = prev.unreadCount;
      final Conversation updated = mapped.copyWith(
        unreadCount: incrementUnread ? prevUnread + 1 : prevUnread,
        disappearingTimer: prev.disappearingTimer,
        wallpaperId: prev.wallpaperId,
        themeColorValue: prev.themeColorValue,
        pinnedMessageId: prev.pinnedMessageId,
        muteLabel: prev.muteLabel,
        groupDescription: prev.groupDescription,
        onlyAdminsCanSend: prev.onlyAdminsCanSend,
        approveNewMembers: prev.approveNewMembers,
        inviteLink: prev.inviteLink,
      );
      if (moveToTop) {
        _conversations.removeAt(idx);
        _conversations.insert(0, updated);
      } else {
        _conversations[idx] = updated;
      }
    } else {
      _conversations.insert(
        0,
        mapped.copyWith(unreadCount: incrementUnread ? 1 : 0),
      );
    }
  }

  String _resolveAvatarFor(UserAccount u) {
    if (u.avatarUrl.isNotEmpty) {
      if (u.avatarUrl.startsWith('data:image/') ||
          u.avatarUrl.startsWith('http://') ||
          u.avatarUrl.startsWith('https://')) {
        return u.avatarUrl;
      }
      final int idx = u.avatarUrl.indexOf('/api/uploads/');
      if (idx != -1) {
        return '${_chatService.baseUrl}${u.avatarUrl.substring(idx)}';
      }
      return '${_chatService.baseUrl}${u.avatarUrl}';
    }
    const List<String> avatars = <String>[
      'assets/avatars/elena.jpg',
      'assets/avatars/david.jpg',
      'assets/avatars/marcus.jpg',
      'assets/avatars/sasha.jpg',
    ];
    return avatars[u.id.hashCode.abs() % avatars.length];
  }

  Conversation _mapServerConversation(ServerConversation sc) {
    final String avatar = _resolveAvatarFor(sc.peer);
    final bool peerOnline = _onlineUserIds.contains(sc.peer.id);
    final Contact contact = Contact(
      id: sc.peer.id,
      name: sc.peer.name,
      handle: sc.peer.handle,
      phone: sc.peer.email,
      bio: sc.peer.bio.isNotEmpty ? sc.peer.bio : 'CalyxChat Member',
      statusText: 'End-to-end encrypted direct chat',
      avatarAsset: avatar,
      isOnline: peerOnline,
      isVerified: true,
      lastActiveLabel: peerOnline ? 'Online' : 'Offline',
    );

    final List<ChatMessage> msgs = sc.messages.map((ServerMessage m) {
      final bool isMe = m.senderId == _currentUser?.id;
      final MessageType msgType = switch (m.type) {
        'image' => MessageType.image,
        'video' => MessageType.video,
        'voiceNote' => MessageType.voiceNote,
        'file' => MessageType.file,
        'location' => MessageType.location,
        'contactCard' => MessageType.contactCard,
        'poll' => MessageType.poll,
        'event' => MessageType.event,
        _ => MessageType.text,
      };
      final Map<String, dynamic>? meta = m.meta;
      final List<String> pollOpts = meta?['pollOptions'] is List<dynamic>
          ? (meta!['pollOptions'] as List<dynamic>).map((e) => '$e').toList()
          : const <String>[];
      final Map<String, int> pollVotes = <String, int>{
        for (final String opt in pollOpts) opt: 0,
      };
      final String? resolvedUrl = m.fileUrl == null
          ? null
          : (m.fileUrl!.startsWith('http')
                ? m.fileUrl
                : '${_chatService.baseUrl}${m.fileUrl}');
      return ChatMessage(
        id: m.id,
        senderName: isMe ? 'You' : m.senderName,
        senderAvatar: isMe ? 'assets/avatars/you.jpg' : avatar,
        text: m.text,
        timestamp: m.timestamp,
        isMe: isMe,
        isRead: _security.readReceipts,
        type: msgType,
        fileName: m.fileName,
        fileSize: m.fileSize,
        fileUrl: resolvedUrl,
        mimeType: m.mimeType,
        voiceDuration: m.voiceDuration,
        isViewOnce: m.isViewOnce,
        pollOptions: pollOpts,
        pollVotes: pollVotes,
        eventDateTime: meta?['eventDateTime'] as String?,
        eventRsvpStatus: meta?['eventRsvpStatus'] as String?,
        locationLabel: meta?['locationLabel'] as String?,
        sharedContactName: meta?['sharedContactName'] as String?,
        sharedContactPhone: meta?['sharedContactPhone'] as String?,
        waveform: msgType == MessageType.voiceNote
            ? const <double>[
                0.28,
                0.55,
                0.82,
                0.45,
                0.90,
                0.68,
                0.35,
                0.76,
                0.94,
                0.58,
                0.40,
                0.84,
                0.62,
                0.48,
                0.86,
                0.64,
                0.38,
                0.52,
              ]
            : const <double>[],
      );
    }).toList();

    final String lastTime = msgs.isNotEmpty ? msgs.last.timestamp : 'New';
    return Conversation(
      id: sc.id,
      contact: contact,
      messages: msgs,
      lastTime: lastTime,
      previewOverride: msgs.isEmpty ? 'Start a secure conversation' : null,
    );
  }

  @override
  void dispose() {
    _authService.dispose();
    _chatService.dispose();
    super.dispose();
  }

  void setSection(AppSection section) {
    _activeSection = section;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void toggleRightInspector() {
    _showRightInspector = !_showRightInspector;
    notifyListeners();
  }

  void toggleMiniCallMute() {
    _isMiniCallMuted = !_isMiniCallMuted;
    notifyListeners();
  }

  void toggleMiniCallVideo() {
    _isMiniCallVideoOn = !_isMiniCallVideoOn;
    notifyListeners();
  }

  void toggleMiniCallActive() {
    _isMiniCallActive = !_isMiniCallActive;
    notifyListeners();
  }

  void selectConversation(String conversationId) {
    _selectedConversationId = conversationId;
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx != -1) {
      if (!_openChatTabIds.contains(conversationId)) {
        _openChatTabIds.add(conversationId);
      }
      if (_conversations[idx].unreadCount > 0) {
        _conversations[idx] = _conversations[idx].copyWith(unreadCount: 0);
      }
    }
    _activeSection = AppSection.chats;
    notifyListeners();
  }

  void closeChatTab(String conversationId) {
    _openChatTabIds.remove(conversationId);
    if (_selectedConversationId == conversationId) {
      final List<String> remaining = openChatTabIds;
      if (remaining.isNotEmpty) {
        final String nextId = remaining.last;
        _selectedConversationId = nextId;
        final int idx = _conversations.indexWhere((c) => c.id == nextId);
        if (idx != -1 && _conversations[idx].unreadCount > 0) {
          _conversations[idx] = _conversations[idx].copyWith(unreadCount: 0);
        }
      } else {
        _selectedConversationId = _conversations.isNotEmpty
            ? _conversations.first.id
            : '';
      }
    }
    notifyListeners();
  }

  void closeActiveConversation() {
    _selectedConversationId = '';
    notifyListeners();
  }

  Future<void> clearConversationMessages(String conversationId) async {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx != -1) {
      _conversations[idx] = _conversations[idx].copyWith(
        messages: <ChatMessage>[],
        lastTime: '',
        unreadCount: 0,
      );
      notifyListeners();
    }
    final String? token = _authToken;
    if (token != null && conversationId.startsWith('dm_')) {
      try {
        await _chatService.clearConversationMessages(token, conversationId);
      } catch (_) {}
    }
  }

  String get currentUserAvatarUrl {
    final String raw = _currentUser?.avatarUrl ?? '';
    if (raw.isEmpty) return 'assets/avatars/you.jpg';
    if (raw.startsWith('data:image/') ||
        raw.startsWith('http://') ||
        raw.startsWith('https://')) {
      return raw;
    }
    return '${_chatService.baseUrl}$raw';
  }

  Future<String?> updateProfile({
    String? name,
    String? handle,
    String? bio,
    String? avatarUrl,
  }) async {
    final String? token = _authToken;
    if (token == null) return 'Not signed in.';
    try {
      final UserAccount updated = await _authService.updateProfile(
        token,
        name: name,
        handle: handle,
        bio: bio,
        avatarUrl: avatarUrl,
      );
      _currentUser = updated;
      notifyListeners();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return 'Failed to update profile: $e';
    }
  }

  Future<String?> updateProfileImage({
    required String fileName,
    required List<int> bytes,
  }) async {
    final String? token = _authToken;
    if (token == null) return 'Not signed in.';
    final String lower = fileName.toLowerCase();
    final String mimeType = lower.endsWith('.png')
        ? 'image/png'
        : (lower.endsWith('.webp')
            ? 'image/webp'
            : (lower.endsWith('.gif') ? 'image/gif' : 'image/jpeg'));
    try {
      if (bytes.length <= 250 * 1024) {
        final String dataUrl = 'data:$mimeType;base64,${base64Encode(bytes)}';
        return await updateProfile(avatarUrl: dataUrl);
      }
      final UploadedFileResult uploaded = await _chatService.uploadFile(
        token,
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      return await updateProfile(avatarUrl: uploaded.url);
    } catch (e) {
      if (e.toString().contains('Authentication required')) {
        await logout();
        return 'Session expired. Please log in again.';
      }
      return 'Failed to upload photo: $e';
    }
  }

  Future<void> selectContactById(String contactId) async {
    final int existing = _conversations.indexWhere(
      (c) => c.contact.id == contactId,
    );
    if (existing != -1) {
      selectConversation(_conversations[existing].id);
      return;
    }
    if (_authToken != null && contactId.startsWith('usr_')) {
      try {
        final ServerConversation sc = await _chatService.startConversation(
          _authToken!,
          contactId,
        );
        _upsertServerConversation(sc, moveToTop: true, incrementUnread: false);
        _selectedConversationId = sc.id;
        _activeSection = AppSection.chats;
        notifyListeners();
        return;
      } catch (_) {}
    }
    final Contact? contact = _contacts
        .where((c) => c.id == contactId)
        .cast<Contact?>()
        .firstOrNull;
    if (contact != null) {
      final String newConvId = 'conv_${contact.id}';
      _conversations.insert(
        0,
        Conversation(
          id: newConvId,
          contact: contact,
          lastTime: 'Just now',
          messages: <ChatMessage>[
            ChatMessage(
              id: 'm_welcome_${contact.id}',
              senderName: contact.name,
              senderAvatar: contact.avatarAsset,
              text: 'Connected securely with end-to-end encryption.',
              timestamp: 'Now',
              isMe: false,
            ),
          ],
        ),
      );
      _selectedConversationId = newConvId;
      _activeSection = AppSection.chats;
      notifyListeners();
    }
  }

  Future<bool> sendLiveInviteToContact(
    String contactId, {
    required String roomId,
    required String roomTitle,
    required String hostName,
  }) async {
    String convId = '';
    final int existing = _conversations.indexWhere(
      (Conversation c) => c.contact.id == contactId,
    );
    if (existing != -1) {
      convId = _conversations[existing].id;
    } else if (_authToken != null && contactId.startsWith('usr_')) {
      try {
        final ServerConversation sc = await _chatService.startConversation(
          _authToken!,
          contactId,
        );
        _upsertServerConversation(sc, moveToTop: true, incrementUnread: false);
        convId = sc.id;
      } catch (_) {}
    }
    if (convId.isEmpty) {
      final Contact? contact = _contacts
          .where((Contact c) => c.id == contactId)
          .cast<Contact?>()
          .firstOrNull;
      if (contact == null) return false;
      convId = 'conv_${contact.id}';
      _conversations.insert(
        0,
        Conversation(
          id: convId,
          contact: contact,
          lastTime: 'Just now',
          messages: <ChatMessage>[
            ChatMessage(
              id: 'm_welcome_${contact.id}',
              senderName: contact.name,
              senderAvatar: contact.avatarAsset,
              text: 'Connected securely with end-to-end encryption.',
              timestamp: 'Now',
              isMe: false,
            ),
          ],
        ),
      );
      notifyListeners();
    }
    final String link = 'https://calyxchat-app.cloud.run/?live=$roomId';
    final String text =
        '🔴 $hostName is LIVE now: "$roomTitle"\nJoin here: $link';
    sendTextMessage(convId, text);
    return true;
  }

  void sendTextMessage(String conversationId, String text) {
    final String clean = text.trim();
    if (clean.isEmpty) return;
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;

    final ChatMessage msg = ChatMessage(
      id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
      senderName: 'You',
      senderAvatar: 'assets/avatars/you.jpg',
      text: clean,
      timestamp: _formattedNow(),
      isMe: true,
      isRead: _security.readReceipts,
      type: MessageType.text,
    );

    final List<ChatMessage> updated = List<ChatMessage>.from(
      _conversations[idx].messages,
    )..add(msg);
    _conversations[idx] = _conversations[idx].copyWith(
      messages: updated,
      lastTime: msg.timestamp,
      unreadCount: 0,
    );
    SoundService.instance.playMessageSent();
    notifyListeners();

    if (conversationId.startsWith('dm_') && _authToken != null) {
      _chatService
          .sendMessage(_authToken!, conversationId: conversationId, text: clean)
          .catchError((Object e) {
            if (e.toString().contains('Authentication required')) {
              logout();
            }
            return ServerMessage(
              id: msg.id,
              conversationId: conversationId,
              senderId: _currentUser?.id ?? '',
              senderName: _currentUser?.name ?? 'You',
              text: clean,
              timestamp: msg.timestamp,
              createdAt: '',
            );
          });
    }
  }

  Future<void> sendFileAttachment(
    String conversationId, {
    required String fileName,
    required List<int> bytes,
    String mimeType = 'application/octet-stream',
    bool isViewOnce = false,
  }) async {
    final String? token = _authToken;
    if (token == null) {
      throw Exception('Please log in to send attachments.');
    }
    try {
      final UploadedFileResult uploaded = await _chatService.uploadFile(
        token,
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      await _chatService.sendMessage(
        token,
        conversationId: conversationId,
        text: '',
        type: uploaded.kind,
        fileName: uploaded.fileName,
        fileSize: uploaded.fileSize,
        fileUrl: uploaded.url,
        mimeType: uploaded.mimeType,
        isViewOnce: isViewOnce,
      );
    } catch (e) {
      if (e.toString().contains('Authentication required')) {
        await logout();
        throw Exception('Session expired. Please log in again.');
      }
      rethrow;
    }
  }

  Future<void> sendVoiceNoteAttachment(
    String conversationId, {
    required String fileName,
    required List<int> bytes,
    required String durationLabel,
    String mimeType = 'audio/webm',
    bool isViewOnce = false,
  }) async {
    final String? token = _authToken;
    if (token == null) {
      throw Exception('Please log in to send voice notes.');
    }
    try {
      final UploadedFileResult uploaded = await _chatService.uploadFile(
        token,
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      await _chatService.sendMessage(
        token,
        conversationId: conversationId,
        text: 'Voice Note',
        type: 'voiceNote',
        fileName: uploaded.fileName,
        fileSize: uploaded.fileSize,
        fileUrl: uploaded.url,
        mimeType: uploaded.mimeType,
        voiceDuration: durationLabel,
        isViewOnce: isViewOnce,
      );
    } catch (e) {
      if (e.toString().contains('Authentication required')) {
        await logout();
        throw Exception('Session expired. Please log in again.');
      }
      rethrow;
    }
  }

  void sendVoiceNote(String conversationId, {String? customTranscript}) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;

    final ChatMessage msg = ChatMessage(
      id: 'voice_${DateTime.now().microsecondsSinceEpoch}',
      senderName: 'You',
      senderAvatar: 'assets/avatars/you.jpg',
      text: 'Voice Note',
      timestamp: _formattedNow(),
      isMe: true,
      isRead: _security.readReceipts,
      type: MessageType.voiceNote,
      voiceDuration: '0:18',
      voiceTranscript: customTranscript ?? 'Sounds great! Sending over my quick audio summary before our HD sync.',
      voiceAccuracy: '97% Accuracy',
      waveform: const <double>[
        0.25,
        0.55,
        0.80,
        0.42,
        0.92,
        0.65,
        0.30,
        0.74,
        0.95,
        0.58,
        0.36,
        0.84,
        0.62,
        0.48,
        0.88,
        0.70,
        0.40,
        0.66,
        0.35,
        0.22,
      ],
    );

    final List<ChatMessage> updated = List<ChatMessage>.from(
      _conversations[idx].messages,
    )..add(msg);
    _conversations[idx] = _conversations[idx].copyWith(
      messages: updated,
      lastTime: msg.timestamp,
    );
    notifyListeners();
  }

  void sendSampleAttachment(String conversationId) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;

    final ChatMessage msg = ChatMessage(
      id: 'file_${DateTime.now().microsecondsSinceEpoch}',
      senderName: 'You',
      senderAvatar: 'assets/avatars/you.jpg',
      text: 'Shared design file',
      timestamp: _formattedNow(),
      isMe: true,
      isRead: _security.readReceipts,
      type: MessageType.file,
      fileName: 'Calyx-Botanical-Tokens.png',
      fileSize: '2.8 MB',
      mediaAsset: 'assets/media/studio_plant.jpg',
    );

    final List<ChatMessage> updated = List<ChatMessage>.from(
      _conversations[idx].messages,
    )..add(msg);
    _conversations[idx] = _conversations[idx].copyWith(
      messages: updated,
      lastTime: msg.timestamp,
    );
    notifyListeners();
  }

  void addNewContact({
    required String name,
    required String handle,
    required String phone,
    required String bio,
  }) {
    final String id = 'c_${DateTime.now().millisecondsSinceEpoch}';
    final String normalizedHandle = handle.startsWith('@')
        ? handle
        : '@$handle';
    final Contact contact = Contact(
      id: id,
      name: name.trim(),
      handle: normalizedHandle.trim(),
      phone: phone.trim().isEmpty ? '+1 (555) 390-1824' : phone.trim(),
      bio: bio.trim().isEmpty
          ? 'Connected on CalyxChat · End-to-End Encrypted 🌿'
          : bio.trim(),
      statusText: '🌱 Connecting naturally · Available',
      avatarAsset: 'assets/avatars/marcus.jpg',
      isOnline: true,
      sharedMediaCount: 0,
      lastActiveLabel: 'Online',
    );
    _contacts.add(contact);
    final Conversation conv = Conversation(
      id: 'conv_$id',
      contact: contact,
      lastTime: 'Just now',
      unreadCount: 0,
      messages: <ChatMessage>[
        ChatMessage(
          id: 'm_init_$id',
          senderName: contact.name,
          senderAvatar: contact.avatarAsset,
          text: 'Hi! Excited to connect securely on CalyxChat.',
          timestamp: _formattedNow(),
          isMe: false,
        ),
      ],
    );
    _conversations.insert(0, conv);
    _selectedConversationId = conv.id;
    _activeSection = AppSection.chats;
    notifyListeners();
  }

  void toggleMuteContact(String contactId) {
    _updateContact(contactId, (c) => c.copyWith(muted: !c.muted));
  }

  void toggleBlockContact(String contactId) {
    _updateContact(contactId, (c) => c.copyWith(blocked: !c.blocked));
  }

  void updateContactInfo(
    String contactId, {
    String? name,
    String? handle,
    String? phone,
    String? bio,
    String? statusText,
  }) {
    _updateContact(
      contactId,
      (Contact c) => c.copyWith(
        name: name?.trim().isNotEmpty == true ? name!.trim() : c.name,
        handle: handle?.trim().isNotEmpty == true ? handle!.trim() : c.handle,
        phone: phone != null ? phone.trim() : c.phone,
        bio: bio != null ? bio.trim() : c.bio,
        statusText: statusText != null ? statusText.trim() : c.statusText,
      ),
    );
  }

  void deleteContact(String contactId) {
    _contacts.removeWhere((Contact c) => c.id == contactId);
    final List<String> removedConvIds = _conversations
        .where((Conversation conv) => conv.contact.id == contactId)
        .map((Conversation conv) => conv.id)
        .toList();
    _conversations.removeWhere(
      (Conversation conv) => conv.contact.id == contactId,
    );
    if (removedConvIds.contains(_selectedConversationId)) {
      _selectedConversationId = '';
    }
    notifyListeners();
  }

  void _updateContact(String contactId, Contact Function(Contact) transform) {
    _contacts = _contacts
        .map((c) => c.id == contactId ? transform(c) : c)
        .toList();
    _conversations = _conversations
        .map(
          (conv) => conv.contact.id == contactId
              ? conv.copyWith(contact: transform(conv.contact))
              : conv,
        )
        .toList();
    notifyListeners();
  }

  void _applyPresence(Set<String> onlineIds, {bool notify = true}) {
    _onlineUserIds = Set<String>.from(onlineIds);
    for (int i = 0; i < _conversations.length; i++) {
      final Conversation c = _conversations[i];
      if (c.id.startsWith('dm_')) {
        final bool online = _onlineUserIds.contains(c.contact.id);
        _conversations[i] = c.copyWith(
          contact: c.contact.copyWith(
            isOnline: online,
            lastActiveLabel: online ? 'Online' : 'Offline',
          ),
        );
      }
    }
    for (int i = 0; i < _contacts.length; i++) {
      final Contact ct = _contacts[i];
      final bool online = _onlineUserIds.contains(ct.id);
      _contacts[i] = ct.copyWith(
        isOnline: online,
        lastActiveLabel: online ? 'Online' : 'Offline',
      );
    }
    if (notify) {
      notifyListeners();
    }
  }

  LoungeAudioService? _loungeAudio;

  bool get isLoungeMuted => _loungeAudio?.isMuted ?? false;
  bool get isLoungeSpeakerOn => _loungeAudio?.isSpeakerOn ?? true;

  void toggleLoungeMute() {
    if (_loungeAudio == null) return;
    _loungeAudio!.setMuted(!_loungeAudio!.isMuted);
    notifyListeners();
  }

  Future<void> toggleLoungeSpeaker() async {
    if (_loungeAudio == null) return;
    await _loungeAudio!.setSpeakerphoneOn(!_loungeAudio!.isSpeakerOn);
    notifyListeners();
  }

  bool _isLoungeMinimized = false;
  int _loungeDiamonds = 200;
  int _loungeDiamondsSpent = 0;
  int _loungeSvipLevel = 0;
  bool _loungeInvisibleEntry = false;
  final Set<int> _loungeCheckInDays = <int>{};
  final Set<String> _loungeMissionsClaimed = <String>{};
  final Set<String> _loungeFollowedIds = <String>{};

  List<VoiceLounge> _voiceLounges = <VoiceLounge>[];
  List<ServerGroupInfo> _serverGroups = <ServerGroupInfo>[];

  List<VoiceLounge> get voiceLounges => _voiceLounges.isNotEmpty
      ? List<VoiceLounge>.unmodifiable(_voiceLounges)
      : <VoiceLounge>[_voiceLounge];
  List<ServerGroupInfo> get serverGroups =>
      List<ServerGroupInfo>.unmodifiable(_serverGroups);
  List<ServerGroupInfo> get publicGroups => _serverGroups
      .where((ServerGroupInfo g) => g.isPublic)
      .toList(growable: false);

  bool get isLoungeMinimized => _isLoungeMinimized;
  int get loungeDiamonds => _loungeDiamonds;
  int get loungeWealthLevel => 1 + (_loungeDiamondsSpent ~/ 100);
  int get loungeSvipLevel => _loungeSvipLevel;
  bool get loungeInvisibleEntry => _loungeInvisibleEntry;
  Set<int> get loungeCheckInDays => Set.unmodifiable(_loungeCheckInDays);
  Set<String> get loungeMissionsClaimed =>
      Set.unmodifiable(_loungeMissionsClaimed);
  Set<String> get loungeFollowedIds => Set.unmodifiable(_loungeFollowedIds);

  void setLoungeMinimized(bool v) {
    _isLoungeMinimized = v;
    notifyListeners();
  }

  void toggleFollowLoungeUser(String userId) {
    if (_loungeFollowedIds.contains(userId)) {
      _loungeFollowedIds.remove(userId);
    } else {
      _loungeFollowedIds.add(userId);
    }
    notifyListeners();
  }

  void addFreeTestDiamonds(int amount) {
    _loungeDiamonds += amount;
    notifyListeners();
  }

  void setLoungeSvip(int level) {
    _loungeSvipLevel = level.clamp(0, 10);
    notifyListeners();
  }

  void setLoungeInvisibleEntry(bool v) {
    _loungeInvisibleEntry = v;
    notifyListeners();
  }

  bool claimLoungeCheckIn(int day) {
    if (_loungeCheckInDays.contains(day)) return false;
    _loungeCheckInDays.add(day);
    _loungeDiamonds += day * 15;
    notifyListeners();
    return true;
  }

  bool claimLoungeMission(String missionId, int rewardDiamonds) {
    if (_loungeMissionsClaimed.contains(missionId)) return false;
    _loungeMissionsClaimed.add(missionId);
    _loungeDiamonds += rewardDiamonds;
    notifyListeners();
    return true;
  }

  Contact _contactFromUserAccount(UserAccount u) {
    final bool online =
        u.id == _currentUser?.id || _onlineUserIds.contains(u.id);
    return Contact(
      id: u.id,
      name: u.name,
      handle: u.handle,
      phone: u.email,
      bio: u.bio.isNotEmpty ? u.bio : 'CalyxChat Member',
      statusText: 'In Voice Lounge',
      avatarAsset: _resolveAvatarFor(u),
      isOnline: online,
      isVerified: true,
      lastActiveLabel: online ? 'Online' : 'Offline',
    );
  }

  void _applyServerVoiceLounge(ServerVoiceLounge lounge) {
    final List<Contact> speakers =
        lounge.participants.map(_contactFromUserAccount).toList();
    final bool joined =
        _currentUser != null &&
        lounge.participants.any((UserAccount u) => u.id == _currentUser!.id);
    final Map<String, dynamic> raw = lounge.rawJson;

    final List<VoiceLoungeSeat> parsedSeats = <VoiceLoungeSeat>[];
    final List<dynamic> rawSeats =
        raw['seats'] as List<dynamic>? ?? <dynamic>[];
    for (int i = 0; i < rawSeats.length; i++) {
      final dynamic item = rawSeats[i];
      if (item is Map<String, dynamic>) {
        final Map<String, dynamic>? uMap =
            item['user'] as Map<String, dynamic>?;
        final Contact? seatUser = uMap != null
            ? _contactFromUserAccount(UserAccount.fromJson(uMap))
            : null;
        parsedSeats.add(
          VoiceLoungeSeat(
            index: (item['index'] as num?)?.toInt() ?? i,
            user: seatUser,
            isLocked: item['isLocked'] == true,
            isMuted: item['isMuted'] == true,
            isHost: item['isHost'] == true || i == 0,
            isSpeaking: seatUser != null && !(item['isMuted'] == true),
            diamondsReceived: (item['diamondsReceived'] as num?)?.toInt() ?? 0,
            timerEndsAtMs: (item['timerEndsAtMs'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }
    if (parsedSeats.isEmpty) {
      for (int i = 0; i < 16; i++) {
        parsedSeats.add(VoiceLoungeSeat(index: i, isHost: i == 0));
      }
    }

    final List<VoiceLoungeChatMsg> parsedMsgs = <VoiceLoungeChatMsg>[];
    for (final dynamic m in (raw['messages'] as List<dynamic>? ?? <dynamic>[])) {
      if (m is Map<String, dynamic>) {
        parsedMsgs.add(
          VoiceLoungeChatMsg(
            id: m['id'] as String? ?? '',
            senderId: m['senderId'] as String? ?? '',
            senderName: m['senderName'] as String? ?? 'User',
            text: m['text'] as String? ?? '',
            timestamp: m['timestamp'] as String? ?? '',
            senderAvatar: m['senderAvatar'] as String? ?? '',
            wealthLevel: (m['wealthLevel'] as num?)?.toInt() ?? 1,
            svipLevel: (m['svipLevel'] as num?)?.toInt() ?? 0,
            fanBadge: m['fanBadge'] as String? ?? '',
            isSystem: m['isSystem'] == true,
          ),
        );
      }
    }

    final List<VoiceLoungeRedPacket> parsedPackets = <VoiceLoungeRedPacket>[];
    for (final dynamic p
        in (raw['redPackets'] as List<dynamic>? ?? <dynamic>[])) {
      if (p is Map<String, dynamic>) {
        parsedPackets.add(
          VoiceLoungeRedPacket(
            id: p['id'] as String? ?? '',
            senderName: p['senderName'] as String? ?? 'User',
            totalDiamonds: (p['totalDiamonds'] as num?)?.toInt() ?? 0,
            remainingDiamonds: (p['remainingDiamonds'] as num?)?.toInt() ?? 0,
            maxClaims: (p['maxClaims'] as num?)?.toInt() ?? 1,
            claimedUserIds:
                (p['claimedUserIds'] as List<dynamic>? ?? <dynamic>[])
                    .map((dynamic e) => e.toString())
                    .toList(),
          ),
        );
      }
    }

    final Map<String, dynamic>? pkMap = raw['pk'] as Map<String, dynamic>?;
    final VoiceLoungePk? parsedPk = pkMap != null
        ? VoiceLoungePk(
            active: pkMap['active'] == true,
            leftLabel: pkMap['leftLabel'] as String? ?? 'Team Emerald',
            rightLabel: pkMap['rightLabel'] as String? ?? 'Team Gold',
            leftPoints: (pkMap['leftPoints'] as num?)?.toInt() ?? 0,
            rightPoints: (pkMap['rightPoints'] as num?)?.toInt() ?? 0,
            endsAtMs: (pkMap['endsAtMs'] as num?)?.toInt() ?? 0,
          )
        : null;

    final List<VoiceLoungeEvent> parsedEvents = <VoiceLoungeEvent>[];
    for (final dynamic ev
        in (raw['scheduledEvents'] as List<dynamic>? ?? <dynamic>[])) {
      if (ev is Map<String, dynamic>) {
        parsedEvents.add(
          VoiceLoungeEvent(
            id: ev['id'] as String? ?? '',
            title: ev['title'] as String? ?? '',
            hostName: ev['hostName'] as String? ?? 'Host',
            scheduledAtMs: (ev['scheduledAtMs'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }

    final Map<String, String> parsedCp = <String, String>{};
    if (raw['cpPairs'] is Map) {
      (raw['cpPairs'] as Map<dynamic, dynamic>).forEach((dynamic k, dynamic v) {
        parsedCp[k.toString()] = v.toString();
      });
    }

    _voiceLounge = VoiceLounge(
      id: lounge.id,
      title: lounge.title,
      speakers: speakers,
      listenerCount: speakers.length,
      isJoined: joined,
      hostId: raw['hostId'] as String? ?? '',
      hostName: raw['hostName'] as String? ?? 'Host',
      notice:
          raw['notice'] as String? ??
          'Welcome to CalyxChat Voice Lounge! Be respectful & have fun.',
      seatCount: (raw['seatCount'] as num?)?.toInt() ?? 8,
      roomLevel: (raw['roomLevel'] as num?)?.toInt() ?? 1,
      roomXp: (raw['roomXp'] as num?)?.toInt() ?? 0,
      themeId: raw['themeId'] as String? ?? 'emerald',
      customWallpaperPath: _voiceLounge.customWallpaperPath,
      pinCode: raw['pinCode'] as String? ?? '',
      friendsOnly: raw['friendsOnly'] == true,
      slowModeSeconds: (raw['slowModeSeconds'] as num?)?.toInt() ?? 0,
      blockedWords: (raw['blockedWords'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(),
      adminIds: (raw['adminIds'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(),
      bannedIds: (raw['bannedIds'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(),
      micQueueIds: (raw['micQueueIds'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(),
      seats: parsedSeats,
      messages: parsedMsgs,
      redPackets: parsedPackets,
      treasureProgress: (raw['treasureProgress'] as num?)?.toInt() ?? 0,
      bgmTitle: raw['bgmTitle'] as String? ?? 'Chill Lo-fi',
      bgmPlaying: raw['bgmPlaying'] == true,
      bgmVolume: (raw['bgmVolume'] as num?)?.toDouble() ?? 0.4,
      voiceEffect: raw['voiceEffect'] as String? ?? 'Natural',
      pk: parsedPk,
      scheduledEvents: parsedEvents,
      fanClubMembers: (raw['fanClubMembers'] as List<dynamic>? ?? <dynamic>[])
          .map((dynamic e) => e.toString())
          .toList(),
      cpPairs: parsedCp,
      familyName: raw['familyName'] as String? ?? 'Calyx Royals',
      familyPoints: (raw['familyPoints'] as num?)?.toInt() ?? 1250,
      category: raw['category'] as String? ?? 'Trending',
    );
    final int existingIdx = _voiceLounges.indexWhere(
      (VoiceLounge v) => v.id == _voiceLounge.id,
    );
    if (existingIdx != -1) {
      final List<VoiceLounge> copy = List<VoiceLounge>.from(_voiceLounges);
      copy[existingIdx] = _voiceLounge;
      _voiceLounges = copy;
    } else {
      _voiceLounges = <VoiceLounge>[_voiceLounge, ..._voiceLounges];
    }
    if (joined && _loungeAudio != null) {
      _loungeAudio!.syncParticipants(
        lounge.participants.map((UserAccount u) => u.id).toList(),
      );
    } else if (!joined && _loungeAudio != null) {
      _loungeAudio!.leave();
      _loungeAudio = null;
    }
  }

  VoiceLounge _parseServerVoiceLounge(ServerVoiceLounge lounge) {
    final List<Contact> speakers =
        lounge.participants.map(_contactFromUserAccount).toList();
    final bool joined =
        _currentUser != null &&
        lounge.participants.any((UserAccount u) => u.id == _currentUser!.id);
    final Map<String, dynamic> raw = lounge.rawJson;
    final List<VoiceLoungeSeat> parsedSeats = <VoiceLoungeSeat>[];
    final List<dynamic> rawSeats =
        raw['seats'] as List<dynamic>? ?? <dynamic>[];
    for (int i = 0; i < rawSeats.length; i++) {
      final dynamic item = rawSeats[i];
      if (item is Map<String, dynamic>) {
        final Map<String, dynamic>? uMap =
            item['user'] as Map<String, dynamic>?;
        final Contact? seatUser = uMap != null
            ? _contactFromUserAccount(UserAccount.fromJson(uMap))
            : null;
        parsedSeats.add(
          VoiceLoungeSeat(
            index: (item['index'] as num?)?.toInt() ?? i,
            user: seatUser,
            isLocked: item['isLocked'] == true,
            isMuted: item['isMuted'] == true,
            isHost: item['isHost'] == true || i == 0,
            isSpeaking: seatUser != null && !(item['isMuted'] == true),
            diamondsReceived: (item['diamondsReceived'] as num?)?.toInt() ?? 0,
            timerEndsAtMs: (item['timerEndsAtMs'] as num?)?.toInt() ?? 0,
          ),
        );
      }
    }
    if (parsedSeats.isEmpty) {
      for (int i = 0; i < 16; i++) {
        parsedSeats.add(VoiceLoungeSeat(index: i, isHost: i == 0));
      }
    }
    return VoiceLounge(
      id: lounge.id,
      title: lounge.title,
      speakers: speakers,
      listenerCount: speakers.length,
      isJoined: joined,
      category: raw['category'] as String? ?? 'Trending',
      hostId: raw['hostId'] as String? ?? '',
      hostName: raw['hostName'] as String? ?? 'Host',
      notice:
          raw['notice'] as String? ??
          'Welcome to CalyxChat Voice Lounge! Be respectful & have fun.',
      seatCount: (raw['seatCount'] as num?)?.toInt() ?? 8,
      roomLevel: (raw['roomLevel'] as num?)?.toInt() ?? 1,
      roomXp: (raw['roomXp'] as num?)?.toInt() ?? 0,
      themeId: raw['themeId'] as String? ?? 'emerald',
      seats: parsedSeats,
    );
  }

  Future<void> performVoiceLoungeAction(Map<String, dynamic> body) async {
    final String action = body['action'] as String? ?? '';
    if (action == 'send_gift') {
      final int cost = (body['diamonds'] as num?)?.toInt() ?? 0;
      if (cost > 0) {
        if (_loungeDiamonds < cost) return;
        _loungeDiamonds -= cost;
        _loungeDiamondsSpent += cost;
      }
    } else if (action == 'drop_red_packet') {
      final int cost = (body['totalDiamonds'] as num?)?.toInt() ?? 0;
      if (cost > 0) {
        if (_loungeDiamonds < cost) return;
        _loungeDiamonds -= cost;
        _loungeDiamondsSpent += cost;
      }
    } else if (action == 'set_custom_wallpaper') {
      _voiceLounge = _voiceLounge.copyWith(
        customWallpaperPath: body['path'] as String? ?? '',
      );
      notifyListeners();
      return;
    }
    final String? token = _authToken;
    if (token == null) {
      notifyListeners();
      return;
    }
    try {
      final ServerVoiceLounge updated = _voiceLounge.id == 'lounge_main'
          ? await _chatService.voiceLoungeAction(token, body)
          : await _chatService.operateVoiceLoungeRoom(
              token,
              _voiceLounge.id,
              'action',
              body,
            );
      _applyServerVoiceLounge(updated);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshVoiceLounges() async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final List<ServerVoiceLounge> list =
          await _chatService.fetchVoiceLounges(token);
      _voiceLounges = list.map(_parseServerVoiceLounge).toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<VoiceLounge?> createVoiceLoungeRoom({
    required String title,
    String category = 'Trending',
    String notice = '',
  }) async {
    final String? token = _authToken;
    if (token == null) return null;
    try {
      final ServerVoiceLounge created = await _chatService.createVoiceLoungeRoom(
        token,
        title: title,
        category: category,
        notice: notice,
      );
      _applyServerVoiceLounge(created);
      await refreshVoiceLounges();
      return _voiceLounge;
    } catch (_) {
      return null;
    }
  }

  Future<void> updateVoiceLoungeRoom(
    String roomId, {
    String? title,
    String? category,
    String? notice,
  }) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final ServerVoiceLounge updated = await _chatService.updateVoiceLoungeRoom(
        token,
        roomId,
        title: title,
        category: category,
        notice: notice,
      );
      if (_voiceLounge.id == roomId) {
        _applyServerVoiceLounge(updated);
      }
      await refreshVoiceLounges();
    } catch (_) {}
  }

  Future<void> deleteVoiceLoungeRoom(String roomId) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      await _chatService.deleteVoiceLoungeRoom(token, roomId);
      _voiceLounges.removeWhere((VoiceLounge v) => v.id == roomId);
      if (_voiceLounge.id == roomId && _voiceLounges.isNotEmpty) {
        _voiceLounge = _voiceLounges.first;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> joinVoiceLoungeRoom(String roomId) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final ServerVoiceLounge updated = await _chatService.operateVoiceLoungeRoom(
        token,
        roomId,
        'join',
      );
      _applyServerVoiceLounge(updated);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> leaveVoiceLoungeRoom(String roomId) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final ServerVoiceLounge updated = await _chatService.operateVoiceLoungeRoom(
        token,
        roomId,
        'leave',
      );
      _applyServerVoiceLounge(updated);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> deleteChannel(String channelId) async {
    final String? token = _authToken;
    if (token != null) {
      try {
        await _chatService.deleteChannel(token, channelId);
      } catch (_) {}
    }
    _channels.removeWhere((CommunityChannel ch) => ch.id == channelId);
    notifyListeners();
  }

  Future<void> refreshServerGroups() async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      _serverGroups = await _chatService.fetchGroups(token);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> createServerGroup({
    required String name,
    required List<Contact> members,
    String description = '',
    required bool isPublic,
  }) async {
    createGroupConversation(
      name: name,
      members: members,
      description: isPublic ? '[Public] $description' : description,
    );
    final String? token = _authToken;
    if (token == null) return;
    try {
      await _chatService.createServerGroup(
        token,
        name: name,
        description: description,
        isPublic: isPublic,
        memberIds: members.map((Contact c) => c.id).toList(),
      );
      await refreshServerGroups();
    } catch (_) {}
  }

  Future<void> updateServerGroup(
    String groupId, {
    String? name,
    String? description,
    bool? isPublic,
  }) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      await _chatService.updateServerGroup(
        token,
        groupId,
        name: name,
        description: description,
        isPublic: isPublic,
      );
      await refreshServerGroups();
    } catch (_) {}
  }

  Future<void> deleteServerGroup(String groupId) async {
    final String? token = _authToken;
    if (token != null) {
      try {
        await _chatService.deleteServerGroup(token, groupId);
      } catch (_) {}
    }
    _serverGroups.removeWhere((ServerGroupInfo g) => g.id == groupId);
    notifyListeners();
  }

  Future<void> joinOrLeaveServerGroup(String groupId, bool join) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final ServerGroupInfo grp = await _chatService.joinOrLeaveGroup(
        token,
        groupId,
        join,
      );
      if (join &&
          !_conversations.any((Conversation c) => c.id == grp.id)) {
        createGroupConversation(
          name: grp.name,
          members: const <Contact>[],
          description: grp.description,
        );
      }
      await refreshServerGroups();
    } catch (_) {}
  }

  Future<void> toggleVoiceLoungeJoin() async {
    final String? token = _authToken;
    final bool joining = !_voiceLounge.isJoined;
    if (token == null) {
      _voiceLounge = _voiceLounge.copyWith(
        isJoined: joining,
        listenerCount: (_voiceLounge.listenerCount + (joining ? 1 : -1)).clamp(
          0,
          9999,
        ),
      );
      notifyListeners();
      return;
    }
    try {
      final ServerVoiceLounge updated = joining
          ? await _chatService.joinVoiceLounge(token)
          : await _chatService.leaveVoiceLounge(token);
      if (joining && _currentUser != null) {
        await _loungeAudio?.leave();
        _loungeAudio = LoungeAudioService(
          store: this,
          myUserId: _currentUser!.id,
        );
        await _loungeAudio!.start(
          updated.participants.map((UserAccount u) => u.id).toList(),
        );
      } else if (!joining) {
        await _loungeAudio?.leave();
        _loungeAudio = null;
        _isLoungeMinimized = false;
      }
      _applyServerVoiceLounge(updated);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> renameVoiceLounge(String title) async {
    final String clean = title.trim();
    if (clean.isEmpty) return;
    final String? token = _authToken;
    if (token == null) {
      _voiceLounge = _voiceLounge.copyWith(title: clean);
      notifyListeners();
      return;
    }
    try {
      final ServerVoiceLounge updated = await _chatService.renameVoiceLounge(
        token,
        clean,
      );
      _applyServerVoiceLounge(updated);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> startVoiceLoungeWithTitle(String title) async {
    await renameVoiceLounge(title);
    if (!_voiceLounge.isJoined) {
      await toggleVoiceLoungeJoin();
    }
  }

  List<LiveRoom> _liveRooms = <LiveRoom>[];
  String? _activeLiveRoomId;
  bool _isLiveMinimized = false;
  LiveGiftEvent? _lastLiveGift;
  LiveReactionEvent? _lastLiveReaction;
  String? _liveBlockedMessage;
  String? _pendingCameraRequestHost;

  List<LiveRoom> get liveRooms => List<LiveRoom>.unmodifiable(_liveRooms);
  String? get activeLiveRoomId => _activeLiveRoomId;
  bool get isLiveMinimized => _isLiveMinimized;
  LiveGiftEvent? get lastLiveGift => _lastLiveGift;
  LiveReactionEvent? get lastLiveReaction => _lastLiveReaction;
  String? get liveBlockedMessage => _liveBlockedMessage;
  String? get pendingCameraRequestHost => _pendingCameraRequestHost;

  String? consumeLiveBlockedMessage() {
    final String? msg = _liveBlockedMessage;
    _liveBlockedMessage = null;
    return msg;
  }

  String? consumePendingCameraRequestHost() {
    final String? host = _pendingCameraRequestHost;
    _pendingCameraRequestHost = null;
    return host;
  }

  LiveRoom? get activeLiveRoom {
    if (_activeLiveRoomId == null) return null;
    for (final LiveRoom r in _liveRooms) {
      if (r.id == _activeLiveRoomId) return r;
    }
    return null;
  }

  void setLiveMinimized(bool minimized) {
    _isLiveMinimized = minimized;
    notifyListeners();
  }

  void clearLiveGiftBanner() {
    _lastLiveGift = null;
    notifyListeners();
  }

  void clearLiveReactionBanner() {
    _lastLiveReaction = null;
    notifyListeners();
  }

  void _upsertLiveRoom(LiveRoom room) {
    final int idx = _liveRooms.indexWhere((LiveRoom r) => r.id == room.id);
    if (idx == -1) {
      _liveRooms = <LiveRoom>[room, ..._liveRooms];
    } else {
      final List<LiveRoom> copy = List<LiveRoom>.from(_liveRooms);
      copy[idx] = room;
      _liveRooms = copy;
    }
  }

  void _applyLiveRoomsUpdate(List<LiveRoom> rooms) {
    _liveRooms = rooms;
    final String? myId = _currentUser?.id;
    final LiveRoom? current = activeLiveRoom;
    if (_activeLiveRoomId != null &&
        (current == null ||
            (myId != null && current.blockedIds.contains(myId)))) {
      if (current != null &&
          myId != null &&
          current.blockedIds.contains(myId)) {
        _liveBlockedMessage =
            'You were blocked from this live room by the host.';
      }
      _activeLiveRoomId = null;
      _isLiveMinimized = false;
      _loungeAudio?.leave();
      _loungeAudio = null;
    } else if (_activeLiveRoomId != null &&
        _loungeAudio != null &&
        current != null) {
      final List<String> speakerIds = current.seats
          .where((LiveSeat s) => s.user != null)
          .map((LiveSeat s) => s.user!.id)
          .toList();
      _loungeAudio!.syncParticipants(speakerIds);
      if (myId != null) {
        LiveSeat? mySeat;
        for (final LiveSeat s in current.seats) {
          if (s.user?.id == myId) {
            mySeat = s;
            break;
          }
        }
        if (mySeat == null) {
          if (_loungeAudio!.isVideoOn) {
            _loungeAudio!.setVideoEnabled(false);
          }
        } else {
          _loungeAudio!.setMuted(mySeat.muted);
          if (mySeat.videoOn != _loungeAudio!.isVideoOn) {
            _loungeAudio!.setVideoEnabled(mySeat.videoOn);
          }
        }
      }
    }
  }

  void _appendLiveRoomMessage(String roomId, LiveChatMessage msg) {
    final int idx = _liveRooms.indexWhere((LiveRoom r) => r.id == roomId);
    if (idx == -1) return;
    final LiveRoom r = _liveRooms[idx];
    if (r.messages.any((LiveChatMessage m) => m.id == msg.id)) return;
    final List<LiveChatMessage> msgs = List<LiveChatMessage>.from(r.messages)
      ..add(msg);
    if (msgs.length > 50) msgs.removeRange(0, msgs.length - 50);
    final List<LiveRoom> copy = List<LiveRoom>.from(_liveRooms);
    copy[idx] = LiveRoom(
      id: r.id,
      title: r.title,
      hostId: r.hostId,
      hostName: r.hostName,
      mode: r.mode,
      layout: r.layout,
      bigScreenUserId: r.bigScreenUserId,
      seats: r.seats,
      listeners: r.listeners,
      handRaised: r.handRaised,
      pk: r.pk,
      messages: msgs,
      likes: r.likes,
    );
    _liveRooms = copy;
  }

  Future<void> refreshLiveRooms() async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      _liveRooms = await _chatService.fetchLiveRooms(token);
      notifyListeners();
    } catch (_) {}
  }

  Future<LiveRoom?> createAndEnterLiveRoom({
    required String title,
    String mode = 'voice',
    String layout = 'nine_seat',
  }) async {
    final String? token = _authToken;
    if (token == null) return null;
    try {
      final LiveRoom room = await _chatService.createLiveRoom(
        token,
        title: title,
        mode: mode,
        layout: layout,
      );
      _upsertLiveRoom(room);
      _activeLiveRoomId = room.id;
      _isLiveMinimized = false;
      await _startLoungeAudioForRoom(room);
      notifyListeners();
      return room;
    } catch (_) {
      return null;
    }
  }

  Future<LiveRoom?> joinLiveRoomById(
    String roomId, {
    bool asSpeaker = false,
  }) async {
    final String? token = _authToken;
    if (token == null) return null;
    try {
      final LiveRoom room = await _chatService.joinLiveRoom(
        token,
        roomId,
        asSpeaker: asSpeaker,
      );
      _upsertLiveRoom(room);
      _activeLiveRoomId = room.id;
      _isLiveMinimized = false;
      await _startLoungeAudioForRoom(room);
      notifyListeners();
      return room;
    } catch (_) {
      return null;
    }
  }

  RTCVideoRenderer? liveVideoRendererFor(String userId) {
    final LoungeAudioService? svc = _loungeAudio;
    if (svc == null) return null;
    if (userId == _currentUser?.id) return svc.localVideoRenderer;
    return svc.remoteRendererFor(userId);
  }

  bool get isLiveFrontCamera => _loungeAudio?.isFrontCamera ?? true;

  Future<void> switchLiveCamera() async {
    await _loungeAudio?.switchCamera();
    notifyListeners();
  }

  Future<void> _startLoungeAudioForRoom(LiveRoom room) async {
    final String? myId = _currentUser?.id;
    final String? token = _authToken;
    if (myId == null || token == null) return;
    try {
      await _loungeAudio?.leave();
      _loungeAudio = LoungeAudioService(
        store: this,
        myUserId: myId,
        onRenderersChanged: notifyListeners,
      );
      final List<String> ids = room.seats
          .where((LiveSeat s) => s.user != null)
          .map((LiveSeat s) => s.user!.id)
          .toList();
      final bool initialVideo = room.seats.any(
        (LiveSeat s) => s.user?.id == myId && s.videoOn,
      );
      await _loungeAudio!.start(ids, initialVideo: initialVideo);
    } catch (_) {
      await _loungeAudio?.leave();
      _loungeAudio = null;
    }
  }

  Future<void> leaveActiveLiveRoom() async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    _activeLiveRoomId = null;
    _isLiveMinimized = false;
    _lastLiveGift = null;
    _lastLiveReaction = null;
    await _loungeAudio?.leave();
    _loungeAudio = null;
    notifyListeners();
    if (token != null && roomId != null) {
      try {
        await _chatService.leaveLiveRoom(token, roomId);
        _liveRooms = await _chatService.fetchLiveRooms(token);
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> updateLiveSeat({
    required int seatIndex,
    required String action,
    String? targetUserId,
  }) async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (token == null || roomId == null) return;
    try {
      final LiveRoom room = await _chatService.updateLiveRoomSeat(
        token,
        roomId: roomId,
        seatIndex: seatIndex,
        action: action,
        targetUserId: targetUserId,
      );
      _upsertLiveRoom(room);
      final String? myId = _currentUser?.id;
      if (myId != null && _loungeAudio != null) {
        LiveSeat? mySeat;
        for (final LiveSeat s in room.seats) {
          if (s.user?.id == myId) {
            mySeat = s;
            break;
          }
        }
        if (mySeat == null) {
          await _loungeAudio!.setVideoEnabled(false);
        } else {
          _loungeAudio!.setMuted(mySeat.muted);
          if (mySeat.videoOn != _loungeAudio!.isVideoOn) {
            await _loungeAudio!.setVideoEnabled(mySeat.videoOn);
          }
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateLiveHand({
    required String action,
    String? targetUserId,
  }) async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (token == null || roomId == null) return;
    try {
      final LiveRoom room = await _chatService.updateLiveRoomHand(
        token,
        roomId: roomId,
        action: action,
        targetUserId: targetUserId,
      );
      _upsertLiveRoom(room);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateLiveMode({
    String? title,
    String? mode,
    String? layout,
    String? bigScreenUserId,
    bool? pkActive,
    String? pkRightName,
    bool pkReset = false,
    List<LiveGoalItem>? goals,
  }) async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (token == null || roomId == null) return;
    try {
      final LiveRoom room = await _chatService.updateLiveRoomMode(
        token,
        roomId: roomId,
        title: title,
        mode: mode,
        layout: layout,
        bigScreenUserId: bigScreenUserId,
        pkActive: pkActive,
        pkRightName: pkRightName,
        pkReset: pkReset,
        goals: goals,
      );
      _upsertLiveRoom(room);
      if (mode == 'voice') {
        await _loungeAudio?.setVideoEnabled(false);
      } else if (mode == 'video') {
        await _loungeAudio?.setVideoEnabled(true);
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> sendLiveChat(String text) async {
    final String clean = text.trim();
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (clean.isEmpty || token == null || roomId == null) return;
    try {
      final LiveChatMessage? msg = await _chatService.sendLiveRoomChat(
        token,
        roomId: roomId,
        text: clean,
      );
      if (msg != null) {
        _appendLiveRoomMessage(roomId, msg);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> likeActiveLiveRoom() async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (token == null || roomId == null) return;
    try {
      final LiveRoom? updated = await _chatService.likeLiveRoom(token, roomId);
      if (updated != null) {
        _upsertLiveRoom(updated);
        _lastLiveReaction = LiveReactionEvent(
          senderName: _currentUser?.name ?? 'You',
          emoji: '❤️',
          label: 'Liked',
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  int get currentCoins => _currentUser?.coins ?? 500;
  int get currentLevel => _currentUser?.level ?? 0;
  int get currentXp => _currentUser?.xp ?? 0;
  bool get isCurrentUserVerified => _currentUser?.isVerified ?? false;
  String get currentVerifiedTier => _currentUser?.verifiedTier ?? '';
  bool get isCurrentUserAdmin => _currentUser?.isAdmin ?? false;

  List<WalletRechargeRequest> _walletRequests = <WalletRechargeRequest>[];
  List<WalletRechargeRequest> get walletRequests =>
      List<WalletRechargeRequest>.unmodifiable(_walletRequests);

  Future<void> refreshWalletRequests() async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      _walletRequests = await _chatService.fetchWalletRequests(token);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> submitRechargeRequest({
    required int coins,
    required int bonus,
    required String currency,
    required String localPrice,
    required String paymentMethod,
    required String reference,
  }) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      final WalletRechargeRequest created = await _chatService
          .submitRechargeRequest(
            token,
            coins: coins,
            bonus: bonus,
            currency: currency,
            localPrice: localPrice,
            paymentMethod: paymentMethod,
            reference: reference,
          );
      _walletRequests = <WalletRechargeRequest>[created, ..._walletRequests];
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> approveWalletRequest(String requestId) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      final UserAccount updated = await _chatService.approveWalletRequest(
        token,
        requestId,
      );
      if (updated.id == _currentUser?.id) {
        _currentUser = updated;
      }
      await refreshWalletRequests();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> rejectWalletRequest(String requestId) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      await _chatService.rejectWalletRequest(token, requestId);
      await refreshWalletRequests();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> topUpCoins(int amount) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      _currentUser = await _chatService.topUpWallet(token, amount);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> resetMyLevelToZero() async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      _currentUser = await _chatService.resetLevel(token);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> activateVerifiedBadge(String tier) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      _currentUser = await _chatService.applyVerifiedBadge(token, tier);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  List<LiveShortVideo> _liveVideos = <LiveShortVideo>[];
  List<LiveShortVideo> get liveVideos =>
      List<LiveShortVideo>.unmodifiable(_liveVideos);

  Future<String?> sendLiveProfileOtp({
    required String email,
    required String phone,
  }) async {
    final String? token = _authToken;
    if (token == null) return null;
    try {
      return await _chatService.sendLiveProfileOtp(
        token,
        email: email,
        phone: phone,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> verifyLiveProfileOtp({
    required String email,
    required String phone,
    required String region,
    required String otp,
  }) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      _currentUser = await _chatService.verifyLiveProfileOtp(
        token,
        email: email,
        phone: phone,
        region: region,
        otp: otp,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateLiveProfile({
    required String name,
    required String liveUsername,
    required String email,
    required String phone,
    required String region,
    required String bio,
    String? avatarUrl,
    String? password,
  }) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      _currentUser = await _chatService.updateLiveProfile(
        token,
        name: name,
        liveUsername: liveUsername,
        email: email,
        phone: phone,
        region: region,
        bio: bio,
        avatarUrl: avatarUrl,
        password: password,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> uploadLiveMedia({
    required String fileName,
    required List<int> bytes,
    required String mimeType,
  }) async {
    final String? token = _authToken;
    if (token == null) return null;
    try {
      final UploadedFileResult res = await _chatService.uploadFile(
        token,
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      return res.url;
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshLiveVideos() async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      _liveVideos = await _chatService.fetchLiveVideos(token);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> createLiveVideo({
    required String title,
    required String videoUrl,
  }) async {
    final String? token = _authToken;
    if (token == null) return false;
    try {
      final LiveShortVideo created = await _chatService.createLiveVideo(
        token,
        title: title,
        videoUrl: videoUrl,
      );
      _liveVideos = <LiveShortVideo>[created, ..._liveVideos];
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> toggleLiveVideoLike(String videoId) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final LiveShortVideo updated = await _chatService.toggleLiveVideoLike(
        token,
        videoId,
      );
      _liveVideos = _liveVideos
          .map((LiveShortVideo v) => v.id == videoId ? updated : v)
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> recordLiveVideoView(String videoId) async {
    final String? token = _authToken;
    if (token == null) return;
    try {
      final LiveShortVideo updated = await _chatService.recordLiveVideoView(
        token,
        videoId,
      );
      _liveVideos = _liveVideos
          .map((LiveShortVideo v) => v.id == videoId ? updated : v)
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> sendLiveGift({
    required String giftName,
    required String emoji,
    required int points,
    String side = 'left',
    String? recipientId,
    String? recipientName,
  }) async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (token == null || roomId == null) return false;
    try {
      final UserAccount? updated = await _chatService.sendLiveRoomGift(
        token,
        roomId: roomId,
        giftName: giftName,
        emoji: emoji,
        points: points,
        side: side,
        recipientId: recipientId,
        recipientName: recipientName,
      );
      if (updated != null) {
        _currentUser = updated;
        notifyListeners();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> sendLiveReaction({
    required String emoji,
    required String label,
  }) async {
    final String? token = _authToken;
    final String? roomId = _activeLiveRoomId;
    if (token == null || roomId == null) return;
    try {
      await _chatService.sendLiveRoomReaction(
        token,
        roomId: roomId,
        emoji: emoji,
        label: label,
      );
    } catch (_) {}
  }

  void postChannelMessage(String channelId, String text) {
    final String clean = text.trim();
    if (clean.isEmpty) return;
    final int idx = _channels.indexWhere((c) => c.id == channelId);
    if (idx == -1) return;
    final CommunityChannel ch = _channels[idx];
    final String senderName = _currentUser?.name ?? 'You';
    final List<ChatMessage> updated = List<ChatMessage>.from(ch.messages)
      ..add(
        ChatMessage(
          id: 'chm_${DateTime.now().microsecondsSinceEpoch}',
          senderName: 'You',
          senderAvatar: 'assets/avatars/you.jpg',
          text: clean,
          timestamp: _formattedNow(),
          isMe: true,
        ),
      );
    _channels[idx] = CommunityChannel(
      id: ch.id,
      slug: ch.slug,
      subtitle: ch.subtitle,
      memberCountLabel: ch.memberCountLabel,
      lastSender: senderName,
      lastMessage: clean,
      hasUnread: false,
      isAnnouncement: ch.isAnnouncement,
      messages: updated,
    );
    notifyListeners();

    if (_authToken != null) {
      _chatService
          .postChannelMessage(_authToken!, channelId: channelId, text: clean)
          .catchError(
            (_) => ServerChannel(
              id: ch.id,
              slug: ch.slug,
              subtitle: ch.subtitle,
              memberCountLabel: ch.memberCountLabel,
              lastSender: senderName,
              lastMessage: clean,
              isAnnouncement: ch.isAnnouncement,
              messages: const <ServerMessage>[],
            ),
          );
    }
  }

  void logCall(
    Contact contact, {
    required bool isVideo,
    bool isGroup = false,
    bool isIncoming = false,
    bool isMissed = false,
    bool isRejected = false,
  }) {
    final String status = isRejected
        ? 'Rejected'
        : (isMissed ? 'Missed' : (isVideo ? 'HD Video' : 'HD Voice'));
    _callRecords.insert(
      0,
      CallRecord(
        id: 'call_${DateTime.now().millisecondsSinceEpoch}',
        contact: contact,
        timeLabel: 'Today · ${_formattedNow()}',
        durationLabel: status,
        isVideo: isVideo,
        isIncoming: isIncoming,
        isMissed: isMissed,
        isRejected: isRejected,
        isGroup: isGroup,
      ),
    );
    notifyListeners();
  }

  void clearCallLog() {
    _callRecords.clear();
    notifyListeners();
  }

  void deleteCallRecord(String callId) {
    _callRecords.removeWhere((CallRecord r) => r.id == callId);
    notifyListeners();
  }

  void scheduleCall({
    required String title,
    required String contactName,
    required String dateTimeLabel,
    bool isVideo = true,
  }) {
    _scheduledCalls.insert(
      0,
      ScheduledCall(
        id: 'sched_${DateTime.now().microsecondsSinceEpoch}',
        title: title,
        contactName: contactName,
        dateTimeLabel: dateTimeLabel,
        isVideo: isVideo,
      ),
    );
    notifyListeners();
  }

  CallLinkInfo createCallLink({
    required bool isVideo,
    required bool waitingRoom,
  }) {
    final String code = DateTime.now().millisecondsSinceEpoch
        .toRadixString(36)
        .toUpperCase();
    final CallLinkInfo link = CallLinkInfo(
      url: 'https://calyx.chat/call/$code',
      isVideo: isVideo,
      waitingRoom: waitingRoom,
      createdAt: _formattedNow(),
    );
    _callLinks.insert(0, link);
    notifyListeners();
    return link;
  }

  void toggleSilenceUnknownCallers() {
    _silenceUnknownCallers = !_silenceUnknownCallers;
    notifyListeners();
  }

  void toggleProtectCallIp() {
    _protectCallIp = !_protectCallIp;
    notifyListeners();
  }

  void toggleFavoriteContact(String contactId) {
    _contacts = _contacts
        .map(
          (c) => c.id == contactId ? c.copyWith(isFavorite: !c.isFavorite) : c,
        )
        .toList();
    notifyListeners();
  }

  void setContactCustomList(String contactId, String listName) {
    _contacts = _contacts
        .map((c) => c.id == contactId ? c.copyWith(customList: listName) : c)
        .toList();
    _conversations = _conversations
        .map(
          (conv) => conv.contact.id == contactId
              ? conv.copyWith(
                  contact: conv.contact.copyWith(customList: listName),
                )
              : conv,
        )
        .toList();
    notifyListeners();
  }

  void setConversationMute(
    String convId, {
    required bool muted,
    String? label,
  }) {
    final int idx = _conversations.indexWhere((c) => c.id == convId);
    if (idx == -1) return;
    final Conversation conv = _conversations[idx];
    _conversations[idx] = conv.copyWith(
      contact: conv.contact.copyWith(muted: muted),
      muteLabel: muted ? (label ?? 'Always') : '',
    );
    notifyListeners();
  }

  void setConversationDisappearingTimer(String convId, String timerLabel) {
    final int idx = _conversations.indexWhere((c) => c.id == convId);
    if (idx == -1) return;
    _conversations[idx] = _conversations[idx].copyWith(
      disappearingTimer: timerLabel,
    );
    notifyListeners();
  }

  void setConversationWallpaper(String convId, String wallpaperId) {
    final int idx = _conversations.indexWhere((c) => c.id == convId);
    if (idx == -1) return;
    _conversations[idx] = _conversations[idx].copyWith(
      wallpaperId: wallpaperId,
    );
    notifyListeners();
  }

  void setConversationTheme(String convId, int colorValue) {
    final int idx = _conversations.indexWhere((c) => c.id == convId);
    if (idx == -1) return;
    _conversations[idx] = _conversations[idx].copyWith(
      themeColorValue: colorValue,
    );
    notifyListeners();
  }

  String exportConversationText(String convId) {
    final Conversation? conv = _conversations
        .where((c) => c.id == convId)
        .firstOrNull;
    if (conv == null) return '';
    final StringBuffer buf = StringBuffer();
    buf.writeln('CalyxChat Export — ${conv.contact.name}');
    buf.writeln('----------------------------------------');
    for (final ChatMessage m in conv.messages) {
      buf.writeln('[${m.timestamp}] ${m.senderName}: ${m.text}');
    }
    return buf.toString();
  }

  void _appendLocalMessage(String conversationId, ChatMessage msg) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> updated = List<ChatMessage>.from(
      _conversations[idx].messages,
    )..add(msg);
    _conversations[idx] = _conversations[idx].copyWith(
      messages: updated,
      lastTime: 'Just now',
    );
    notifyListeners();
  }

  void sendReplyMessage(
    String conversationId,
    String text, {
    required ChatMessage replyTo,
  }) {
    final String clean = text.trim();
    if (clean.isEmpty) return;
    _appendLocalMessage(
      conversationId,
      ChatMessage(
        id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
        senderName: 'You',
        senderAvatar: 'assets/avatars/you.jpg',
        text: clean,
        timestamp: _formattedNow(),
        isMe: true,
        isRead: _security.readReceipts,
        replyToId: replyTo.id,
        replyToSender: replyTo.senderName,
        replyToText: replyTo.text.isNotEmpty
            ? replyTo.text
            : (replyTo.fileName ?? 'Attachment'),
      ),
    );
    if (_authToken != null && conversationId.startsWith('dm_')) {
      _chatService
          .sendMessage(
            _authToken!,
            conversationId: conversationId,
            text: '↩️ ${replyTo.senderName}: "${replyTo.text}"\n$clean',
          )
          .catchError((_) => ServerMessage.fromJson(const <String, dynamic>{}));
    }
  }

  void sendPollMessage(
    String conversationId,
    String question,
    List<String> options, {
    bool isViewOnce = false,
  }) {
    if (_authToken != null && conversationId.startsWith('dm_')) {
      _chatService
          .sendMessage(
            _authToken!,
            conversationId: conversationId,
            text: question,
            type: 'poll',
            isViewOnce: isViewOnce,
            meta: <String, dynamic>{'pollOptions': options},
          )
          .catchError((_) => ServerMessage.fromJson(const <String, dynamic>{}));
      return;
    }
    final Map<String, int> initialVotes = <String, int>{
      for (final String opt in options) opt: 0,
    };
    _appendLocalMessage(
      conversationId,
      ChatMessage(
        id: 'poll_${DateTime.now().microsecondsSinceEpoch}',
        senderName: 'You',
        senderAvatar: 'assets/avatars/you.jpg',
        text: question,
        timestamp: _formattedNow(),
        isMe: true,
        isViewOnce: isViewOnce,
        type: MessageType.poll,
        pollOptions: options,
        pollVotes: initialVotes,
      ),
    );
  }

  void votePoll(String conversationId, String messageId, String option) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = _conversations[idx].messages.map((m) {
      if (m.id != messageId) return m;
      final Map<String, int> votes = Map<String, int>.from(m.pollVotes);
      votes[option] = (votes[option] ?? 0) + 1;
      return m.copyWith(pollVotes: votes);
    }).toList();
    _conversations[idx] = _conversations[idx].copyWith(messages: msgs);
    notifyListeners();
  }

  void sendEventMessage(
    String conversationId,
    String title,
    String dateTimeLabel, {
    bool isViewOnce = false,
  }) {
    if (_authToken != null && conversationId.startsWith('dm_')) {
      _chatService
          .sendMessage(
            _authToken!,
            conversationId: conversationId,
            text: title,
            type: 'event',
            isViewOnce: isViewOnce,
            meta: <String, dynamic>{
              'eventDateTime': dateTimeLabel,
              'eventRsvpStatus': 'Going',
            },
          )
          .catchError((_) => ServerMessage.fromJson(const <String, dynamic>{}));
      return;
    }
    _appendLocalMessage(
      conversationId,
      ChatMessage(
        id: 'evt_${DateTime.now().microsecondsSinceEpoch}',
        senderName: 'You',
        senderAvatar: 'assets/avatars/you.jpg',
        text: title,
        timestamp: _formattedNow(),
        isMe: true,
        isViewOnce: isViewOnce,
        type: MessageType.event,
        eventDateTime: dateTimeLabel,
        eventRsvpStatus: 'Going',
      ),
    );
  }

  void rsvpEvent(String conversationId, String messageId, String status) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = _conversations[idx].messages.map((m) {
      if (m.id != messageId) return m;
      return m.copyWith(eventRsvpStatus: status);
    }).toList();
    _conversations[idx] = _conversations[idx].copyWith(messages: msgs);
    notifyListeners();
  }

  void sendLocationMessage(
    String conversationId,
    String locationLabel, {
    bool isViewOnce = false,
  }) {
    if (_authToken != null && conversationId.startsWith('dm_')) {
      _chatService
          .sendMessage(
            _authToken!,
            conversationId: conversationId,
            text: locationLabel,
            type: 'location',
            isViewOnce: isViewOnce,
            meta: <String, dynamic>{'locationLabel': locationLabel},
          )
          .catchError((_) => ServerMessage.fromJson(const <String, dynamic>{}));
      return;
    }
    _appendLocalMessage(
      conversationId,
      ChatMessage(
        id: 'loc_${DateTime.now().microsecondsSinceEpoch}',
        senderName: 'You',
        senderAvatar: 'assets/avatars/you.jpg',
        text: locationLabel,
        timestamp: _formattedNow(),
        isMe: true,
        isViewOnce: isViewOnce,
        type: MessageType.location,
        locationLabel: locationLabel,
      ),
    );
  }

  void sendContactCardMessage(
    String conversationId,
    Contact contact, {
    String? fullDetails,
    bool isViewOnce = false,
  }) {
    final String details =
        fullDetails ??
        (contact.phone.isNotEmpty ? contact.phone : contact.handle);
    if (_authToken != null && conversationId.startsWith('dm_')) {
      _chatService
          .sendMessage(
            _authToken!,
            conversationId: conversationId,
            text: contact.name,
            type: 'contactCard',
            isViewOnce: isViewOnce,
            meta: <String, dynamic>{
              'sharedContactName': contact.name,
              'sharedContactPhone': details,
            },
          )
          .catchError((_) => ServerMessage.fromJson(const <String, dynamic>{}));
      return;
    }
    _appendLocalMessage(
      conversationId,
      ChatMessage(
        id: 'card_${DateTime.now().microsecondsSinceEpoch}',
        senderName: 'You',
        senderAvatar: 'assets/avatars/you.jpg',
        text: contact.name,
        timestamp: _formattedNow(),
        isMe: true,
        isViewOnce: isViewOnce,
        type: MessageType.contactCard,
        sharedContactName: contact.name,
        sharedContactPhone: details,
      ),
    );
  }

  void markViewOnceOpened(String conversationId, String messageId) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = _conversations[idx].messages.map((m) {
      if (m.id != messageId) return m;
      return m.copyWith(viewOnceOpened: true);
    }).toList();
    _conversations[idx] = _conversations[idx].copyWith(messages: msgs);
    notifyListeners();
  }

  void toggleMessageReaction(
    String conversationId,
    String messageId,
    String emoji,
  ) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = _conversations[idx].messages.map((m) {
      if (m.id != messageId) return m;
      final Map<String, int> rx = Map<String, int>.from(m.reactions);
      if (rx.containsKey(emoji)) {
        rx.remove(emoji);
      } else {
        rx[emoji] = 1;
      }
      return m.copyWith(reactions: rx);
    }).toList();
    _conversations[idx] = _conversations[idx].copyWith(messages: msgs);
    notifyListeners();
  }

  void toggleMessageStar(String conversationId, String messageId) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = _conversations[idx].messages.map((m) {
      return m.id == messageId ? m.copyWith(isStarred: !m.isStarred) : m;
    }).toList();
    _conversations[idx] = _conversations[idx].copyWith(messages: msgs);
    notifyListeners();
  }

  void toggleMessagePin(String conversationId, String messageId) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final Conversation conv = _conversations[idx];
    final bool unpinning = conv.pinnedMessageId == messageId;
    final List<ChatMessage> msgs = conv.messages.map((m) {
      if (m.id == messageId) return m.copyWith(isPinned: !unpinning);
      return m.isPinned ? m.copyWith(isPinned: false) : m;
    }).toList();
    _conversations[idx] = conv.copyWith(
      messages: msgs,
      pinnedMessageId: unpinning ? null : messageId,
      clearPinnedMessage: unpinning,
    );
    notifyListeners();
  }

  void editMessage(String conversationId, String messageId, String newText) {
    final String clean = newText.trim();
    if (clean.isEmpty) return;
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = _conversations[idx].messages.map((m) {
      return m.id == messageId ? m.copyWith(text: clean, isEdited: true) : m;
    }).toList();
    _conversations[idx] = _conversations[idx].copyWith(messages: msgs);
    notifyListeners();
  }

  void deleteMessage(
    String conversationId,
    String messageId, {
    bool forEveryone = false,
  }) {
    final int idx = _conversations.indexWhere((c) => c.id == conversationId);
    if (idx == -1) return;
    final List<ChatMessage> msgs = List<ChatMessage>.from(
      _conversations[idx].messages,
    )..removeWhere((m) => m.id == messageId);
    _conversations[idx] = _conversations[idx].copyWith(
      messages: msgs,
      clearPinnedMessage: _conversations[idx].pinnedMessageId == messageId,
    );
    notifyListeners();
    if (conversationId.startsWith('dm_') && _authToken != null) {
      _chatService
          .deleteConversationMessage(_authToken!, conversationId, messageId)
          .catchError((_) {});
    }
  }

  void forwardMessage(String targetConversationId, ChatMessage source) {
    _appendLocalMessage(
      targetConversationId,
      ChatMessage(
        id: 'fwd_${DateTime.now().microsecondsSinceEpoch}',
        senderName: 'You',
        senderAvatar: 'assets/avatars/you.jpg',
        text: source.text,
        timestamp: _formattedNow(),
        isMe: true,
        type: source.type,
        fileName: source.fileName,
        fileSize: source.fileSize,
        fileUrl: source.fileUrl,
        mimeType: source.mimeType,
      ),
    );
    if (_authToken != null &&
        targetConversationId.startsWith('dm_') &&
        source.text.isNotEmpty) {
      _chatService
          .sendMessage(
            _authToken!,
            conversationId: targetConversationId,
            text: source.text,
          )
          .catchError((_) => ServerMessage.fromJson(const <String, dynamic>{}));
    }
  }

  void updateGroupSettings(
    String convId, {
    String? description,
    bool? onlyAdminsCanSend,
    bool? approveNewMembers,
  }) {
    final int idx = _conversations.indexWhere((c) => c.id == convId);
    if (idx == -1) return;
    _conversations[idx] = _conversations[idx].copyWith(
      groupDescription: description,
      onlyAdminsCanSend: onlyAdminsCanSend,
      approveNewMembers: approveNewMembers,
    );
    notifyListeners();
  }

  void createGroupConversation({
    required String name,
    required List<Contact> members,
    String description = '',
  }) {
    final String id = 'grp_${DateTime.now().microsecondsSinceEpoch}';
    final Contact groupContact = Contact(
      id: id,
      name: name,
      handle: '@${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}',
      phone: '${members.length + 1} members',
      bio: description.isNotEmpty ? description : 'Encrypted Group Chat',
      statusText: '${members.length + 1} members · E2E Encrypted',
      avatarAsset: 'assets/avatars/elena.jpg',
      isGroup: true,
      groupMemberAvatars: members.map((m) => m.avatarAsset).toList(),
      isOnline: true,
    );
    _contacts.insert(0, groupContact);
    _conversations.insert(
      0,
      Conversation(
        id: id,
        contact: groupContact,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'grp_init_$id',
            senderName: 'System',
            senderAvatar: 'assets/avatars/elena.jpg',
            text: 'Group "$name" created with End-to-End Encryption.',
            timestamp: _formattedNow(),
            isMe: false,
          ),
        ],
        lastTime: 'Just now',
        groupDescription: description,
        inviteLink: 'https://calyx.chat/invite/$id',
      ),
    );
    _selectedConversationId = id;
    _activeSection = AppSection.chats;
    notifyListeners();
  }

  void updateSecurity(SecuritySettings updated) {
    _security = updated;
    notifyListeners();
  }

  String _formattedNow() {
    final DateTime now = DateTime.now();
    final int hour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final String min = now.minute.toString().padLeft(2, '0');
    final String suffix = now.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $suffix';
  }

  void _seedInitialData() {
    _contacts = <Contact>[];
    _conversations = <Conversation>[];
    _channels = <CommunityChannel>[];
    _voiceLounge = const VoiceLounge(
      id: 'lounge_main',
      title: 'Live Voice Lounge',
      speakers: <Contact>[],
      listenerCount: 0,
      isJoined: false,
    );
    _callRecords = <CallRecord>[];
    _sharedMedia = <SharedMediaItem>[];
  }

  static int _parseSizeBytes(String? label) {
    if (label == null || label.trim().isEmpty) return 0;
    final RegExpMatch? m = RegExp(
      r'([\d.]+)\s*(B|KB|MB|GB)',
      caseSensitive: false,
    ).firstMatch(label);
    if (m == null) return 0;
    final double val = double.tryParse(m.group(1)!) ?? 0;
    return switch (m.group(2)!.toUpperCase()) {
      'GB' => (val * 1024 * 1024 * 1024).round(),
      'MB' => (val * 1024 * 1024).round(),
      'KB' => (val * 1024).round(),
      _ => val.round(),
    };
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  AppStorageStats computeStorageStats() {
    int mediaBytes = 0;
    int docBytes = 0;
    int voiceBytes = 0;
    int messageBytes = 0;
    int mediaCount = 0;
    int docCount = 0;
    int voiceCount = 0;
    int messageCount = 0;
    final List<RecentDataUsageItem> recent = <RecentDataUsageItem>[];

    for (final Conversation conv in _conversations) {
      for (final ChatMessage msg in conv.messages) {
        messageCount++;
        final int parsed = _parseSizeBytes(msg.fileSize);
        if (msg.type == MessageType.image || msg.type == MessageType.video) {
          final int sz = parsed > 0 ? parsed : 380 * 1024;
          mediaBytes += sz;
          mediaCount++;
          recent.add(
            RecentDataUsageItem(
              title:
                  msg.fileName ??
                  (msg.type == MessageType.video ? 'Video clip' : 'Photo'),
              subtitle: '${conv.contact.name} · ${msg.timestamp}',
              sizeBytes: sz,
              category: 'Media',
            ),
          );
        } else if (msg.type == MessageType.file) {
          final int sz = parsed > 0 ? parsed : 160 * 1024;
          docBytes += sz;
          docCount++;
          recent.add(
            RecentDataUsageItem(
              title: msg.fileName ?? 'Document',
              subtitle: '${conv.contact.name} · ${msg.timestamp}',
              sizeBytes: sz,
              category: 'Document',
            ),
          );
        } else if (msg.type == MessageType.voiceNote) {
          final int sz = parsed > 0 ? parsed : 64 * 1024;
          voiceBytes += sz;
          voiceCount++;
          recent.add(
            RecentDataUsageItem(
              title: 'Voice Note (${msg.voiceDuration ?? '0:05'})',
              subtitle: '${conv.contact.name} · ${msg.timestamp}',
              sizeBytes: sz,
              category: 'Audio',
            ),
          );
        } else {
          messageBytes += msg.text.length * 2 + 256;
        }
      }
    }

    for (final SharedMediaItem item in _sharedMedia) {
      final int sz = _parseSizeBytes(item.sizeLabel);
      if (item.isDocument) {
        docBytes += sz;
        docCount++;
      } else {
        mediaBytes += sz;
        mediaCount++;
      }
      recent.add(
        RecentDataUsageItem(
          title: item.title,
          subtitle: 'Shared · ${item.dateLabel}',
          sizeBytes: sz,
          category: item.isDocument ? 'Document' : 'Media',
        ),
      );
    }

    final int cacheBytes =
        messageBytes + (_callRecords.length * 1024) + (_channels.length * 4096);
    final int totalBytes = mediaBytes + docBytes + voiceBytes + cacheBytes;

    return AppStorageStats(
      totalBytes: totalBytes,
      quotaBytes: 5 * 1024 * 1024 * 1024,
      mediaBytes: mediaBytes,
      mediaCount: mediaCount,
      docBytes: docBytes,
      docCount: docCount,
      voiceBytes: voiceBytes,
      voiceCount: voiceCount,
      cacheBytes: cacheBytes,
      messageCount: messageCount,
      recentItems: recent.reversed.take(15).toList(),
    );
  }

  void clearAppCache() {
    _sharedMedia.clear();
    notifyListeners();
  }
}

class RecentDataUsageItem {
  const RecentDataUsageItem({
    required this.title,
    required this.subtitle,
    required this.sizeBytes,
    required this.category,
  });

  final String title;
  final String subtitle;
  final int sizeBytes;
  final String category;
}

class AppStorageStats {
  const AppStorageStats({
    required this.totalBytes,
    required this.quotaBytes,
    required this.mediaBytes,
    required this.mediaCount,
    required this.docBytes,
    required this.docCount,
    required this.voiceBytes,
    required this.voiceCount,
    required this.cacheBytes,
    required this.messageCount,
    required this.recentItems,
  });

  final int totalBytes;
  final int quotaBytes;
  final int mediaBytes;
  final int mediaCount;
  final int docBytes;
  final int docCount;
  final int voiceBytes;
  final int voiceCount;
  final int cacheBytes;
  final int messageCount;
  final List<RecentDataUsageItem> recentItems;
}

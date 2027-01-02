import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../utils/media_actions.dart';
import '../widgets/calyx_widgets.dart';
import 'live_room_screen.dart';

Future<void> openCalyxLiveHub(BuildContext context, CalyxStore store) async {
  await Future.wait(<Future<void>>[
    store.refreshLiveRooms(),
    store.refreshLiveVideos(),
  ]);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => CalyxLiveHubScreen(store: store)),
  );
}

class CalyxLiveHubScreen extends StatefulWidget {
  const CalyxLiveHubScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<CalyxLiveHubScreen> createState() => _CalyxLiveHubScreenState();
}

class _CalyxLiveHubScreenState extends State<CalyxLiveHubScreen> {
  bool _showSplash = true;
  final GlobalKey<ScaffoldState> _hubScaffoldKey = GlobalKey<ScaffoldState>();
  bool _enteredHub = false;
  bool _forceAuthGate = false;
  bool _editingProfile = false;
  int _hubBottomTab = 4; // 0: Home, 1: Friends, 3: Inbox, 4: Profile
  int _profileTab = 0; // 0: Videos, 1: Private, 2: Reposts, 3: Saved, 4: Liked
  String _homeFeedTab = 'for_you'; // 'following' | 'for_you' | 'explore'
  String _homeSearchQuery = '';
  final TextEditingController _homeSearchCtrl = TextEditingController();

  // Video engagement & creator privacy state
  final Set<String> _savedVideoIds = <String>{};
  final Set<String> _repostedVideoIds = <String>{};
  final Set<String> _pinnedVideoIds = <String>{};
  final Set<String> _followedCreatorIds = <String>{};
  final Map<String, List<Map<String, String>>> _videoComments =
      <String, List<Map<String, String>>>{};
  bool _privateAccount = false;
  String _whoCanComment = 'Everyone';
  String _blockedKeywords = '';
  int _screenTimeMinutes = 0;

  // Extended TikTok features state
  final Set<String> _notInterestedVideoIds = <String>{};
  final Set<String> _blockedCreatorIds = <String>{};
  final Map<String, int> _pinnedCommentIdx = <String, int>{};
  final Set<String> _creatorLikedComments = <String>{};
  final List<Map<String, String>> _stories = <Map<String, String>>[];
  final Map<String, List<String>> _playlists = <String, List<String>>{
    'Favorites Series': <String>[],
  };
  final List<Map<String, String>> _qaList = <Map<String, String>>[
    <String, String>{
      'q': 'Kab live aate ho daily?',
      'a': 'Roz raat 9 PM Qatar time!',
      'by': '@fan_club',
    },
  ];
  final List<Map<String, String>> _drafts = <Map<String, String>>[];
  String _inboxFilter = 'All';
  double _playbackSpeed = 1.0;
  bool _clearDisplayMode = false;
  final List<Map<String, String>> _scheduledVideos = <Map<String, String>>[];
  bool _liveSubscriptionsEnabled = false;
  final List<Map<String, String>> _paidSeries = <Map<String, String>>[
    <String, String>{
      'title': 'Pro Creator Masterclass',
      'price': '200 Coins',
      'episodes': '5',
    },
  ];

  // OTP Step controllers
  final TextEditingController _otpEmailCtrl = TextEditingController();
  final TextEditingController _otpPhoneCtrl = TextEditingController();
  final TextEditingController _otpCodeCtrl = TextEditingController();
  String _selectedRegion = 'Qatar';
  String? _sentDevOtp;
  bool _otpSent = false;
  bool _busy = false;

  // Profile Step controllers
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  final TextEditingController _bioCtrl = TextEditingController();
  String? _uploadedAvatarUrl;

  static const List<String> _regions = <String>[
    'Qatar',
    'Pakistan',
    'UAE',
    'Saudi Arabia',
    'United Kingdom',
    'United States',
    'India',
    'Europe',
  ];

  @override
  void initState() {
    super.initState();
    _syncControllersFromUser();
    _forceAuthGate = Uri.base.queryParameters['auth'] == '1';
    final UserAccount? u = widget.store.currentUser;
    if (u != null && u.liveIdVerified && u.liveProfileReady && !_forceAuthGate) {
      _enteredHub = true;
    }
    Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  void _syncControllersFromUser() {
    final UserAccount? u = widget.store.currentUser;
    if (u == null) return;
    _otpEmailCtrl.text = u.liveEmail.isNotEmpty ? u.liveEmail : u.email;
    _otpPhoneCtrl.text = u.livePhone.isNotEmpty ? u.livePhone : u.phone;
    _selectedRegion = _regions.contains(u.liveRegion) ? u.liveRegion : 'Qatar';
    _nameCtrl.text = u.liveDisplayName.isNotEmpty ? u.liveDisplayName : u.name;
    _usernameCtrl.text = u.liveUsername.isNotEmpty ? u.liveUsername : u.handle;
    _emailCtrl.text = u.liveEmail.isNotEmpty ? u.liveEmail : u.email;
    _phoneCtrl.text = u.livePhone.isNotEmpty ? u.livePhone : u.phone;
    _bioCtrl.text = u.liveBio.isNotEmpty ? u.liveBio : u.bio;
    _uploadedAvatarUrl = u.liveAvatarUrl.isNotEmpty
        ? u.liveAvatarUrl
        : (u.avatarUrl.isNotEmpty ? u.avatarUrl : null);
  }

  @override
  void dispose() {
    _otpEmailCtrl.dispose();
    _otpPhoneCtrl.dispose();
    _otpCodeCtrl.dispose();
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final String email = _otpEmailCtrl.text.trim();
    final String phone = _otpPhoneCtrl.text.trim();
    if (email.isEmpty || phone.length < 7) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid Gmail and phone number.'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    final String? devOtp = await widget.store.sendLiveProfileOtp(
      email: email,
      phone: phone,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _otpSent = devOtp != null;
      _sentDevOtp = devOtp;
    });
  }

  Future<void> _verifyOtp() async {
    setState(() => _busy = true);
    final bool ok = await widget.store.verifyLiveProfileOtp(
      email: _otpEmailCtrl.text.trim(),
      phone: _otpPhoneCtrl.text.trim(),
      region: _selectedRegion,
      otp: _otpCodeCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _syncControllersFromUser();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('OTP Verified! Now complete your Live ID profile.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid OTP. Please check and try again.'),
        ),
      );
    }
  }

  Future<void> _pickAvatar() async {
    final FilePickerResult? res = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (res == null || res.files.isEmpty) return;
    final PlatformFile file = res.files.first;
    if (file.bytes == null) return;
    setState(() => _busy = true);
    final String? url = await widget.store.uploadLiveMedia(
      fileName: file.name,
      bytes: file.bytes!,
      mimeType: 'image/${file.extension ?? 'png'}',
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (url != null) _uploadedAvatarUrl = url;
    });
  }

  Future<void> _saveProfile() async {
    if (_nameCtrl.text.trim().isEmpty || _usernameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Name and Live Username / ID are required.'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    final bool ok = await widget.store.updateLiveProfile(
      name: _nameCtrl.text.trim(),
      liveUsername: _usernameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      region: _selectedRegion,
      bio: _bioCtrl.text.trim(),
      avatarUrl: _uploadedAvatarUrl,
      password: _passwordCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _editingProfile = false;
        _enteredHub = true;
      }
    });
  }

  Future<void> _uploadShortVideo({
    String? initialMode,
    String? initialSound,
  }) async {
    final TextEditingController titleCtrl = TextEditingController(
      text: initialMode != null ? '[$initialMode] ' : '',
    );
    final TextEditingController textOverlayCtrl = TextEditingController();
    final String pickerViewId =
        'calyx-video-picker-${DateTime.now().microsecondsSinceEpoch}';
    String fileName = '';
    Uint8List? bytes;
    String? sizeError;
    String speed = '1x';
    String filter = 'None';
    String effect = initialMode == 'Green Screen' ? 'Green Screen' : 'None';
    String selectedSound = initialSound ?? 'Original Sound';
    bool muteOriginal = false;
    bool autoCaptions = false;
    String selectedSticker = '';
    RangeValues trimRange = const RangeValues(0, 60);
    DateTime? scheduledAt;
    bool copyrightChecked = false;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext sheetCtx) {
        return Dialog(
          backgroundColor: context.calyx.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: StatefulBuilder(
            builder: (BuildContext sCtx, StateSetter setLocal) {
              final CalyxColors c = sCtx.calyx;
              return SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      initialMode ?? 'Create & Upload Short Video',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pick a short clip (up to 22 MB) + Speed, Filter, Music, Text & Trim.',
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    if (kIsWeb)
                      buildWebVideoFilePickerButton(
                        viewId: pickerViewId,
                        label: bytes == null
                            ? '🎬 Choose Video from Gallery'
                            : '🎬 Change Video ($fileName)',
                        onPicked: (String name, Uint8List pickedBytes) {
                          if (!sCtx.mounted) return;
                          setLocal(() {
                            fileName = name;
                            if (pickedBytes.length > 22 * 1024 * 1024) {
                              bytes = null;
                              final String mb =
                                  (pickedBytes.length / (1024 * 1024))
                                      .toStringAsFixed(1);
                              sizeError =
                                  'Video is $mb MB (max 22 MB allowed). Please pick a shorter clip.';
                            } else {
                              bytes = pickedBytes;
                              sizeError = null;
                              if (titleCtrl.text.trim().isEmpty) {
                                titleCtrl.text = name.replaceAll(
                                  RegExp(r'\.[^.]+$'),
                                  '',
                                );
                              }
                            }
                          });
                        },
                      )
                    else
                      FilledButton.icon(
                        onPressed: () async {
                          final FilePickerResult? res = await FilePicker
                              .platform
                              .pickFiles(type: FileType.video, withData: true);
                          if (res == null || res.files.isEmpty) return;
                          final PlatformFile file = res.files.first;
                          Uint8List? data = file.bytes;
                          if ((data == null || data.isEmpty) &&
                              file.path != null &&
                              file.path!.isNotEmpty) {
                            try {
                              data = await XFile(file.path!).readAsBytes();
                            } catch (_) {}
                          }
                          if (!sCtx.mounted || data == null || data.isEmpty) {
                            return;
                          }
                          setLocal(() {
                            fileName = file.name;
                            if (data!.length > 22 * 1024 * 1024) {
                              bytes = null;
                              final String mb = (data.length / (1024 * 1024))
                                  .toStringAsFixed(1);
                              sizeError =
                                  'Video is $mb MB (max 22 MB allowed). Please pick a shorter clip.';
                            } else {
                              bytes = data;
                              sizeError = null;
                              if (titleCtrl.text.trim().isEmpty) {
                                titleCtrl.text = file.name.replaceAll(
                                  RegExp(r'\.[^.]+$'),
                                  '',
                                );
                              }
                            }
                          });
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: c.accent,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: const Icon(Icons.video_library_rounded),
                        label: Text(
                          bytes == null
                              ? 'Choose Video from Gallery'
                              : 'Change Video ($fileName)',
                        ),
                      ),
                    if (sizeError != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        sizeError!,
                        style: TextStyle(color: c.danger, fontSize: 12),
                      ),
                    ],
                    if (bytes != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: c.accent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.check_circle_rounded,
                              color: c.accent,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '$fileName (${(bytes!.length / (1024 * 1024)).toStringAsFixed(1)} MB)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Video Caption / Title (#hashtags)',
                        hintText: 'Write a short caption...',
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Speed Control
                    Text(
                      'Speed',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: const <String>[
                        '0.3x',
                        '0.5x',
                        '1x',
                        '2x',
                        '3x',
                      ].map((String sp) {
                        return ChoiceChip(
                          label: Text(sp, style: const TextStyle(fontSize: 11)),
                          selected: speed == sp,
                          onSelected: (_) => setLocal(() => speed = sp),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    // Beauty & Filters + Effects
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: filter,
                            decoration: const InputDecoration(
                              labelText: 'Beauty / Filter',
                              isDense: true,
                            ),
                            items: const <String>[
                              'None',
                              'Smooth Beauty',
                              'Warm',
                              'Vivid',
                              'B&W',
                              'Neon',
                            ]
                                .map(
                                  (String f) => DropdownMenuItem<String>(
                                    value: f,
                                    child: Text(
                                      f,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (String? v) {
                              if (v != null) setLocal(() => filter = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: effect,
                            decoration: const InputDecoration(
                              labelText: 'AR Effect',
                              isDense: true,
                            ),
                            items: const <String>[
                              'None',
                              'Sparkle',
                              'Heart Rain',
                              'Glow',
                              'Green Screen',
                            ]
                                .map(
                                  (String ef) => DropdownMenuItem<String>(
                                    value: ef,
                                    child: Text(
                                      ef,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (String? v) {
                              if (v != null) setLocal(() => effect = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Music / Sound Library
                    DropdownButtonFormField<String>(
                      initialValue: selectedSound,
                      decoration: const InputDecoration(
                        labelText: 'Add Sound / Music',
                        prefixIcon: Icon(Icons.music_note_rounded, size: 18),
                        isDense: true,
                      ),
                      items: <String>{
                        selectedSound,
                        'Original Sound',
                        'Trending Beat 2027',
                        'Lo-Fi Chill',
                        'Qawwali Remix',
                        'Calyx Anthem',
                      }
                          .map(
                            (String s) => DropdownMenuItem<String>(
                              value: s,
                              child: Text(
                                s,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? v) {
                        if (v != null) setLocal(() => selectedSound = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    // Text Overlay & Stickers
                    TextField(
                      controller: textOverlayCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Text Overlay on Video',
                        hintText: 'Optional text shown on clip...',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'Stickers:',
                          style: TextStyle(color: c.textSecondary, fontSize: 11.5),
                        ),
                        for (final String st in const <String>[
                          '🔥',
                          '✨',
                          '❤️',
                          '🎵',
                          '😂',
                        ])
                          ChoiceChip(
                            label: Text(st),
                            selected: selectedSticker == st,
                            onSelected: (_) => setLocal(
                              () => selectedSticker =
                                  selectedSticker == st ? '' : st,
                            ),
                          ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text(
                        'Auto-Captions & Mute Original Audio',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: autoCaptions || muteOriginal,
                      onChanged: (bool v) => setLocal(() {
                        autoCaptions = v;
                        muteOriginal = v;
                      }),
                    ),
                    // Video Trimmer
                    Row(
                      children: <Widget>[
                        Text(
                          'Trim: ${trimRange.start.round()}s - ${trimRange.end.round()}s',
                          style: TextStyle(color: c.textSecondary, fontSize: 11),
                        ),
                        Expanded(
                          child: RangeSlider(
                            values: trimRange,
                            min: 0,
                            max: 60,
                            divisions: 12,
                            activeColor: c.accent,
                            onChanged: (RangeValues v) =>
                                setLocal(() => trimRange = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        ActionChip(
                          avatar: Icon(
                            copyrightChecked
                                ? Icons.verified_rounded
                                : Icons.copyright_rounded,
                            size: 16,
                            color: copyrightChecked ? Colors.green : c.accent,
                          ),
                          label: Text(
                            copyrightChecked
                                ? 'Copyright Clear ✓'
                                : 'Run Copyright Check',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () {
                            setLocal(() => copyrightChecked = true);
                          },
                        ),
                        ActionChip(
                          avatar: Icon(
                            Icons.schedule_send_rounded,
                            size: 16,
                            color: c.accent,
                          ),
                          label: Text(
                            scheduledAt == null
                                ? 'Schedule Post'
                                : 'Scheduled: ${scheduledAt!.month}/${scheduledAt!.day} ${scheduledAt!.hour.toString().padLeft(2, '0')}:${scheduledAt!.minute.toString().padLeft(2, '0')}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          onPressed: () async {
                            final DateTime now = DateTime.now();
                            final DateTime? d = await showDatePicker(
                              context: sCtx,
                              initialDate: now.add(const Duration(days: 1)),
                              firstDate: now,
                              lastDate: now.add(const Duration(days: 30)),
                            );
                            if (d == null || !sCtx.mounted) return;
                            final TimeOfDay? t = await showTimePicker(
                              context: sCtx,
                              initialTime: TimeOfDay.now(),
                            );
                            if (t == null || !sCtx.mounted) return;
                            setLocal(() {
                              scheduledAt = DateTime(
                                d.year,
                                d.month,
                                d.day,
                                t.hour,
                                t.minute,
                              );
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _drafts.add(<String, String>{
                                'title': titleCtrl.text.trim().isEmpty
                                    ? 'Untitled Draft'
                                    : titleCtrl.text.trim(),
                                'speed': speed,
                                'filter': filter,
                                'sound': selectedSound,
                                'text': textOverlayCtrl.text.trim(),
                              });
                            });
                            Navigator.of(sheetCtx).pop(false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Saved to Drafts!'),
                              ),
                            );
                          },
                          child: const Text('Save Draft'),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            onPressed: (bytes == null && scheduledAt == null)
                                ? null
                                : () {
                                    if (scheduledAt != null) {
                                      setState(() {
                                        _scheduledVideos.add(<String, String>{
                                          'title': titleCtrl.text.trim().isEmpty
                                              ? 'Scheduled Post'
                                              : titleCtrl.text.trim(),
                                          'time': scheduledAt!
                                              .toIso8601String(),
                                          'sound': selectedSound,
                                        });
                                      });
                                      Navigator.of(sheetCtx).pop(false);
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Video scheduled for ${scheduledAt!.month}/${scheduledAt!.day} at ${scheduledAt!.hour.toString().padLeft(2, '0')}:${scheduledAt!.minute.toString().padLeft(2, '0')}!',
                                              ),
                                            ),
                                          );
                                      return;
                                    }
                                    final String extra = <String>[
                                      if (selectedSticker.isNotEmpty)
                                        selectedSticker,
                                      if (filter != 'None') '#$filter',
                                      if (effect != 'None')
                                        '#${effect.replaceAll(' ', '')}',
                                      if (autoCaptions) '#CC',
                                    ].join(' ');
                                    if (extra.isNotEmpty &&
                                        !titleCtrl.text.contains(extra)) {
                                      titleCtrl.text =
                                          '${titleCtrl.text.trim()} $extra'
                                              .trim();
                                    }
                                    Navigator.of(sheetCtx).pop(true);
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                            ),
                            child: Text(
                              scheduledAt != null
                                  ? 'Schedule Post'
                                  : 'Post Video',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );

    if (confirmed != true || bytes == null || bytes!.isEmpty) return;

    String ext = 'mp4';
    final int dot = fileName.lastIndexOf('.');
    if (dot != -1 && dot < fileName.length - 1) {
      ext = fileName.substring(dot + 1).toLowerCase();
    }

    setState(() => _busy = true);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Uploading $fileName...')));
    }
    final String? url = await widget.store.uploadLiveMedia(
      fileName: fileName,
      bytes: bytes!,
      mimeType: 'video/$ext',
    );
    bool ok = false;
    if (url != null) {
      ok = await widget.store.createLiveVideo(
        title: titleCtrl.text.trim(),
        videoUrl: url,
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Short video uploaded to your Live profile!'
              : 'Video upload failed. Please try a shorter clip.',
        ),
      ),
    );
  }

  void _openVideoViewer(LiveShortVideo v) {
    widget.store.recordLiveVideoView(v.id);
    final List<LiveShortVideo> allVideos = widget.store.liveVideos;
    final int initialIdx = allVideos.indexWhere((item) => item.id == v.id);
    final PageController pageCtrl = PageController(
      initialPage: initialIdx >= 0 ? initialIdx : 0,
    );
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext pCtx) {
          return StatefulBuilder(
            builder: (BuildContext _, void Function(void Function()) setLocal) {
              return AnimatedBuilder(
                animation: widget.store,
                builder: (BuildContext _, __) {
                  final CalyxColors c = context.calyx;
                  final List<LiveShortVideo> feed =
                      widget.store.liveVideos.isNotEmpty
                      ? widget.store.liveVideos
                      : <LiveShortVideo>[v];
                  return Scaffold(
                    backgroundColor: Colors.black,
                    body: PageView.builder(
                      controller: pageCtrl,
                      scrollDirection: Axis.vertical,
                      itemCount: feed.length,
                      onPageChanged: (int idx) {
                        if (idx >= 0 && idx < feed.length) {
                          widget.store.recordLiveVideoView(feed[idx].id);
                        }
                      },
                      itemBuilder: (BuildContext _, int idx) {
                        final LiveShortVideo current = feed[idx];
                        final bool isSaved = _savedVideoIds.contains(
                          current.id,
                        );
                        final bool isReposted = _repostedVideoIds.contains(
                          current.id,
                        );
                        final bool isPinned = _pinnedVideoIds.contains(
                          current.id,
                        );
                        final int commentCount =
                            (_videoComments[current.id] ??
                                    <Map<String, String>>[])
                                .length;
                        final String resolvedUrl =
                            current.videoUrl.startsWith('/')
                            ? '${Uri.base.origin}${current.videoUrl}'
                            : current.videoUrl;
                        final List<String> tags = RegExp(r'#\w+')
                            .allMatches(current.title)
                            .map((Match m) => m.group(0)!)
                            .toList();
                        final String tagLine = tags.isNotEmpty
                            ? tags.join(' ')
                            : '#calyxlive #foryou #trending';

                        double seekValue = 0.25;
                        return StatefulBuilder(
                          builder: (BuildContext _, void Function(void Function()) setVid) {
                            return GestureDetector(
                              onLongPress: () => _showVideoLongPressSheet(
                                current,
                                () {
                                  setLocal(() {});
                                  setVid(() {});
                                },
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: <Widget>[
                                  // Full-screen playable video
                                  if (resolvedUrl.isNotEmpty)
                                    Positioned.fill(
                                      child: kIsWeb
                                          ? buildWebVideoPlayer(
                                              url: resolvedUrl,
                                              viewId:
                                                  'calyx_live_fs_${current.id}_${current.videoUrl.hashCode}',
                                            )
                                          : Container(
                                              color: Colors.black,
                                              child: Center(
                                                child: Icon(
                                                  Icons.play_circle_filled_rounded,
                                                  color: c.accent,
                                                  size: 72,
                                                ),
                                              ),
                                            ),
                                    )
                                  else
                                    Container(
                                      color: Colors.black,
                                      child: Center(
                                        child: Icon(
                                          Icons.play_circle_filled_rounded,
                                          color: c.accent,
                                          size: 72,
                                        ),
                                      ),
                                    ),

                                  if (!_clearDisplayMode) ...<Widget>[
                                    // Subtle bottom gradient for readable captions
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      height: 210,
                                      child: IgnorePointer(
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: <Color>[
                                                Colors.transparent,
                                                Colors.black.withValues(alpha: 0.78),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],

                            // Top Bar: Back + Title/Feed + Views + Pin
                            SafeArea(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  10,
                                  8,
                                  12,
                                  0,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    IconButton(
                                      onPressed: () => Navigator.of(pCtx).pop(),
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black
                                            .withValues(alpha: 0.45),
                                      ),
                                      icon: const Icon(
                                        Icons.arrow_back_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const Spacer(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.48,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          const Icon(
                                            Icons.visibility_rounded,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${current.viewsCount}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      tooltip: isPinned
                                          ? 'Unpin Video'
                                          : 'Pin to Profile',
                                      style: IconButton.styleFrom(
                                        backgroundColor: Colors.black
                                            .withValues(alpha: 0.45),
                                      ),
                                      icon: Icon(
                                        isPinned
                                            ? Icons.push_pin_rounded
                                            : Icons.push_pin_outlined,
                                        color: isPinned
                                            ? c.accent
                                            : Colors.white,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          if (isPinned) {
                                            _pinnedVideoIds.remove(current.id);
                                          } else {
                                            _pinnedVideoIds.add(current.id);
                                          }
                                        });
                                        setLocal(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // LEFT Vertical Engagement Bar (per user design)
                            Positioned(
                              left: 12,
                              bottom: 72,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: <Widget>[
                                      CircleAvatar(
                                        radius: 21,
                                        backgroundColor: c.accentSoft,
                                        backgroundImage:
                                            current.userAvatarUrl.isNotEmpty
                                            ? NetworkImage(
                                                current.userAvatarUrl,
                                              )
                                            : null,
                                        child: current.userAvatarUrl.isEmpty
                                            ? Text(
                                                current.userName.isNotEmpty
                                                    ? current.userName[0]
                                                          .toUpperCase()
                                                    : '?',
                                                style: TextStyle(
                                                  color: c.accent,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              )
                                            : null,
                                      ),
                                      Positioned(
                                        bottom: -6,
                                        left: 0,
                                        right: 0,
                                        child:
                                            (current.userId !=
                                                    (widget
                                                            .store
                                                            .currentUser
                                                            ?.id ??
                                                        '') &&
                                                !_followedCreatorIds.contains(
                                                  current.userId,
                                                ))
                                            ? Center(
                                                child: GestureDetector(
                                                  onTap: () {
                                                    setState(() {
                                                      _followedCreatorIds.add(
                                                        current.userId,
                                                      );
                                                    });
                                                    setLocal(() {});
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      SnackBar(
                                                        content: Text(
                                                          'Followed ${current.userName}',
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  child: Container(
                                                    width: 18,
                                                    height: 18,
                                                    decoration:
                                                        const BoxDecoration(
                                                          color:
                                                              Colors.pinkAccent,
                                                          shape:
                                                              BoxShape.circle,
                                                        ),
                                                    child: const Icon(
                                                      Icons.add_rounded,
                                                      color: Colors.white,
                                                      size: 13,
                                                    ),
                                                  ),
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  _VideoActionChip(
                                    icon: current.likedByMe
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    label: '${current.likesCount}',
                                    color: current.likedByMe
                                        ? const Color(0xFF10B981)
                                        : Colors.white,
                                    onTap: () => widget.store
                                        .toggleLiveVideoLike(current.id),
                                  ),
                                  const SizedBox(height: 12),
                                  _VideoActionChip(
                                    icon: Icons.chat_bubble_rounded,
                                    label: '$commentCount',
                                    color: Colors.white,
                                    onTap: () async {
                                      await _openVideoCommentsSheet(current);
                                      setLocal(() {});
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  _VideoActionChip(
                                    icon: isSaved
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    label: isSaved ? 'Saved' : 'Save',
                                    color: isSaved
                                        ? Colors.amber
                                        : Colors.white,
                                    onTap: () {
                                      setState(() {
                                        if (isSaved) {
                                          _savedVideoIds.remove(current.id);
                                        } else {
                                          _savedVideoIds.add(current.id);
                                        }
                                      });
                                      setLocal(() {});
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  _VideoActionChip(
                                    icon: Icons.repeat_rounded,
                                    label: isReposted ? 'Reposted' : 'Repost',
                                    color: isReposted ? c.accent : Colors.white,
                                    onTap: () {
                                      setState(() {
                                        if (isReposted) {
                                          _repostedVideoIds.remove(current.id);
                                        } else {
                                          _repostedVideoIds.add(current.id);
                                        }
                                      });
                                      setLocal(() {});
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  _VideoActionChip(
                                    icon: Icons.share_rounded,
                                    label: 'Share',
                                    color: Colors.white,
                                    onTap: () {
                                      Clipboard.setData(
                                        const ClipboardData(
                                          text: 'https://calyxchat-app.cloud.run/live/',
                                        ),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Video link copied to share!',
                                              ),
                                            ),
                                          );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            // Bottom Creator Name, Caption & #Tags (clear of left bar)
                            Positioned(
                              left: 78,
                              right: 16,
                              bottom: 24,
                              child: IgnorePointer(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            current.userName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              shadows: <Shadow>[
                                                Shadow(
                                                  color: Colors.black87,
                                                  blurRadius: 6,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          current.userHandle,
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.85,
                                            ),
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      current.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w500,
                                        shadows: <Shadow>[
                                          Shadow(
                                            color: Colors.black87,
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    GestureDetector(
                                      onTap: () => _openTagOrSoundSheet(
                                        title: tagLine,
                                        isSound: false,
                                        feed: feed,
                                      ),
                                      child: Text(
                                        tagLine,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: c.accent,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          shadows: const <Shadow>[
                                            Shadow(
                                              color: Colors.black,
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    GestureDetector(
                                      onTap: () => _openTagOrSoundSheet(
                                        title:
                                            'Original Sound - ${current.userName}',
                                        isSound: true,
                                        feed: feed,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(
                                            alpha: 0.45,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: Colors.white24,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            const Icon(
                                              Icons.music_note_rounded,
                                              color: Colors.white,
                                              size: 13,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                'Original Sound · ${current.userName} · ${_playbackSpeed}x',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Video Seek Bar
                            if (!_clearDisplayMode)
                              Positioned(
                                left: 12,
                                right: 12,
                                bottom: 2,
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2.5,
                                    thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 5,
                                    ),
                                    overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 10,
                                    ),
                                  ),
                                  child: Slider(
                                    value: seekValue,
                                    activeColor: Colors.white,
                                    inactiveColor: Colors.white24,
                                    onChanged: (double v) {
                                      setVid(() => seekValue = v);
                                    },
                                  ),
                                ),
                              ),
                            if (_clearDisplayMode)
                              Positioned(
                                right: 14,
                                bottom: 18,
                                child: FilledButton.icon(
                                  onPressed: () {
                                    setState(() => _clearDisplayMode = false);
                                    setVid(() {});
                                  },
                                  icon: const Icon(
                                    Icons.visibility_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Show Controls'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.black54,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showVideoLongPressSheet(
    LiveShortVideo v,
    VoidCallback refresh,
  ) async {
    final CalyxColors c = context.calyx;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Video Options',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Playback Speed',
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: <double>[0.5, 1.0, 1.5, 2.0].map((double sp) {
                    return ChoiceChip(
                      label: Text('${sp}x'),
                      selected: _playbackSpeed == sp,
                      onSelected: (_) {
                        setState(() => _playbackSpeed = sp);
                        refresh();
                        Navigator.of(ctx).pop();
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ActionChip(
                      avatar: Icon(
                        _clearDisplayMode
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: 16,
                      ),
                      label: Text(
                        _clearDisplayMode ? 'Show UI' : 'Clear Display',
                      ),
                      onPressed: () {
                        setState(() => _clearDisplayMode = !_clearDisplayMode);
                        refresh();
                        Navigator.of(ctx).pop();
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.call_split_rounded, size: 16),
                      label: const Text('Duet'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _uploadShortVideo(initialMode: 'Duet with ${v.userName}');
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.content_cut_rounded, size: 16),
                      label: const Text('Stitch'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _uploadShortVideo(
                          initialMode: 'Stitch: ${v.title}',
                        );
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.playlist_add_rounded, size: 16),
                      label: const Text('Add to Playlist'),
                      onPressed: () {
                        setState(() {
                          _playlists
                              .putIfAbsent('Favorites Series', () => <String>[])
                              .add(v.id);
                        });
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Added to Favorites Series playlist!'),
                          ),
                        );
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.thumb_down_outlined, size: 16),
                      label: const Text('Not Interested'),
                      onPressed: () {
                        setState(() => _notInterestedVideoIds.add(v.id));
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('We will show fewer videos like this.'),
                          ),
                        );
                      },
                    ),
                    ActionChip(
                      avatar: Icon(Icons.block_rounded, size: 16, color: c.danger),
                      label: Text(
                        'Block Creator',
                        style: TextStyle(color: c.danger),
                      ),
                      onPressed: () {
                        setState(() => _blockedCreatorIds.add(v.userId));
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Blocked ${v.userName}.'),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openTagOrSoundSheet({
    required String title,
    required bool isSound,
    required List<LiveShortVideo> feed,
  }) async {
    final CalyxColors c = context.calyx;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: c.accentSoft,
                      child: Icon(
                        isSound ? Icons.music_note_rounded : Icons.tag_rounded,
                        color: c.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${feed.length} videos using this ${isSound ? 'sound' : 'hashtag'}',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSound)
                      FilledButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _uploadShortVideo(initialSound: title);
                        },
                        style: FilledButton.styleFrom(backgroundColor: c.accent),
                        child: const Text('Use Sound'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 130,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: feed.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, int i) {
                      final LiveShortVideo item = feed[i];
                      return InkWell(
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _openVideoViewer(item);
                        },
                        child: Container(
                          width: 96,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: c.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.play_circle_fill_rounded,
                                color: c.accent,
                                size: 28,
                              ),
                              const Spacer(),
                              Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openVideoCommentsSheet(LiveShortVideo v) async {
    final CalyxColors c = context.calyx;
    final TextEditingController commentCtrl = TextEditingController();
    String commentFilter = 'All';
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            final List<Map<String, String>> rawList =
                _videoComments[v.id] ?? <Map<String, String>>[];
            final List<Map<String, String>> list = rawList.where((
              Map<String, String> item,
            ) {
              if (commentFilter == 'Questions') {
                return (item['text'] ?? '').contains('?');
              }
              if (commentFilter == 'Unreplied') {
                return !(item['text'] ?? '').startsWith('@');
              }
              if (commentFilter == 'Top') {
                final int origIdx = rawList.indexOf(item);
                return _creatorLikedComments.contains('${v.id}:$origIdx') ||
                    _pinnedCommentIdx[v.id] == origIdx;
              }
              return true;
            }).toList();
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Comments (${list.length})',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <String>['All', 'Unreplied', 'Questions', 'Top']
                          .map((String f) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  f,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                selected: commentFilter == f,
                                onSelected: (_) =>
                                    setLocal(() => commentFilter = f),
                              ),
                            );
                          })
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          _whoCanComment == 'No one'
                              ? 'Comments are turned off by Privacy settings.'
                              : 'No comments yet. Be the first to comment!',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 220),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, int i) {
                          final Map<String, String> item = list[i];
                          final bool isPinned = _pinnedCommentIdx[v.id] == i;
                          final bool isLiked = _creatorLikedComments.contains(
                            '${v.id}:$i',
                          );
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: c.accentSoft,
                                child: Text(
                                  (item['author'] ?? 'U')[0].toUpperCase(),
                                  style: TextStyle(
                                    color: c.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          item['author'] ?? 'User',
                                          style: TextStyle(
                                            color: c.textSecondary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (isPinned) ...<Widget>[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.accent.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'Pinned',
                                              style: TextStyle(
                                                color: c.accent,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (isLiked) ...<Widget>[
                                          const SizedBox(width: 6),
                                          const Text(
                                            '❤️ Creator liked',
                                            style: TextStyle(
                                              color: Colors.pinkAccent,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    Text(
                                      item['text'] ?? '',
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: <Widget>[
                                        GestureDetector(
                                          onTap: () {
                                            commentCtrl.text =
                                                '@${item['author'] ?? 'user'} ';
                                          },
                                          child: Text(
                                            'Reply',
                                            style: TextStyle(
                                              color: c.textSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              _pinnedCommentIdx[v.id] =
                                                  isPinned ? -1 : i;
                                            });
                                            setLocal(() {});
                                          },
                                          child: Text(
                                            isPinned ? 'Unpin' : 'Pin',
                                            style: TextStyle(
                                              color: c.accent,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  isLiked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 16,
                                  color: isLiked
                                      ? Colors.pinkAccent
                                      : c.textSecondary,
                                ),
                                onPressed: () {
                                  setState(() {
                                    final String key = '${v.id}:$i';
                                    if (isLiked) {
                                      _creatorLikedComments.remove(key);
                                    } else {
                                      _creatorLikedComments.add(key);
                                    }
                                  });
                                  setLocal(() {});
                                },
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  if (_whoCanComment != 'No one') ...<Widget>[
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: commentCtrl,
                            style: TextStyle(color: c.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'Add a comment...',
                              hintStyle: TextStyle(color: c.textSecondary),
                              filled: true,
                              fillColor: c.canvas,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(20),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(Icons.send_rounded, color: c.accent),
                          onPressed: () {
                            final String txt = commentCtrl.text.trim();
                            if (txt.isEmpty) return;
                            final List<String> blocked = _blockedKeywords
                                .split(',')
                                .map((e) => e.trim().toLowerCase())
                                .where((e) => e.isNotEmpty)
                                .toList();
                            final String lower = txt.toLowerCase();
                            if (blocked.any((k) => lower.contains(k))) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Comment blocked by Keyword Filter',
                                  ),
                                ),
                              );
                              return;
                            }
                            final String author =
                                widget.store.currentUser?.name ?? 'You';
                            setState(() {
                              _videoComments
                                  .putIfAbsent(
                                    v.id,
                                    () => <Map<String, String>>[],
                                  )
                                  .add(<String, String>{
                                    'author': author,
                                    'text': txt,
                                  });
                            });
                            commentCtrl.clear();
                            setLocal(() {});
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showCreatorAnalyticsSheet(
    UserAccount user,
    List<LiveShortVideo> videos,
  ) {
    final CalyxColors c = context.calyx;
    final int totalViews = videos.fold<int>(0, (s, v) => s + v.viewsCount);
    final int totalLikes = videos.fold<int>(0, (s, v) => s + v.likesCount);
    final double engRate = totalViews > 0
        ? (totalLikes / totalViews) * 100.0
        : 0.0;
    String range = '7d';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            final int mult = range == '7d' ? 1 : (range == '28d' ? 3 : 6);
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(Icons.analytics_rounded, color: c.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Creator Analytics',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        for (final String r in const <String>[
                          '7d',
                          '28d',
                          '60d',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: ChoiceChip(
                              label: Text(r, style: const TextStyle(fontSize: 11)),
                              selected: range == r,
                              onSelected: (_) => setLocal(() => range = r),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 2.1,
                      children: <Widget>[
                        _AnalyticsStatBox(
                          label: 'Video Views ($range)',
                          value: '${totalViews * mult}',
                          icon: Icons.visibility_rounded,
                        ),
                        _AnalyticsStatBox(
                          label: 'Total Likes',
                          value: '${totalLikes * mult}',
                          icon: Icons.favorite_rounded,
                        ),
                        _AnalyticsStatBox(
                          label: 'Followers',
                          value: '${user.followersCount}',
                          icon: Icons.people_rounded,
                        ),
                        _AnalyticsStatBox(
                          label: 'Avg Retention',
                          value: totalViews > 0 ? '68%' : '0%',
                          icon: Icons.timelapse_rounded,
                        ),
                        _AnalyticsStatBox(
                          label: 'Engagement',
                          value: '${engRate.toStringAsFixed(1)}%',
                          icon: Icons.trending_up_rounded,
                        ),
                        _AnalyticsStatBox(
                          label: 'LIVE Diamonds',
                          value: '💎 ${user.coins}',
                          icon: Icons.diamond_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Traffic Sources',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'For You Feed: 64%  ·  Following: 18%  ·  Search: 11%  ·  Sound: 7%',
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Viewer Demographics & Active Hours',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Top Regions: ${user.liveRegion}, Pakistan, UAE  ·  Peak Time: 9 PM - 12 AM  ·  Ages 18–34 (76%)',
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAccountCheckSheet(UserAccount user) {
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.verified_user_rounded, color: Colors.green),
                    const SizedBox(width: 8),
                    Text(
                      'Account Check',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.check_circle, color: Colors.green),
                  title: const Text('Community Guidelines Standing'),
                  subtitle: const Text('Good standing · 0 strikes'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.check_circle, color: Colors.green),
                  title: const Text('For You Feed & LIVE Eligibility'),
                  subtitle: Text(
                    user.liveIdVerified
                        ? 'Eligible for For You, LIVE & PK Battles'
                        : 'Complete Live ID verification for full access',
                  ),
                ),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.check_circle, color: Colors.green),
                  title: Text('Copyright & Audio Standing'),
                  subtitle: Text('No copyright violations detected'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMonetizationHubSheet(
    UserAccount user,
    List<LiveShortVideo> videos,
  ) {
    final CalyxColors c = context.calyx;
    final int totalViews = videos.fold<int>(0, (s, v) => s + v.viewsCount);
    final double estReward = (totalViews / 1000.0) * 0.85;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(Icons.monetization_on_rounded, color: Colors.amber),
                        const SizedBox(width: 8),
                        Text(
                          'Monetization & Creator Rewards',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Creator Rewards Program',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'Est. Rewards: \$${estReward.toStringAsFixed(2)} · RPM \$0.85',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '💎 ${user.coins}',
                            style: const TextStyle(
                              color: Colors.amber,
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('LIVE Subscriptions & Super Fan Badges'),
                      subtitle: const Text(
                        'Monthly subscriber badge & exclusive emotes',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _liveSubscriptionsEnabled,
                      activeColor: c.accent,
                      onChanged: (bool v) {
                        setState(() => _liveSubscriptionsEnabled = v);
                        setLocal(() {});
                      },
                    ),
                    const Divider(),
                    Text(
                      'Paid Video Series (${_paidSeries.length})',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ..._paidSeries.map((Map<String, String> s) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.video_collection_rounded, color: c.accent),
                        title: Text(s['title'] ?? ''),
                        subtitle: Text('${s['episodes']} episodes · ${s['price']}'),
                      );
                    }),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          showWalletSheet(context, widget.store);
                        },
                        style: FilledButton.styleFrom(backgroundColor: c.accent),
                        icon: const Icon(Icons.account_balance_wallet_rounded),
                        label: const Text('Open Diamond & Coin Wallet'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCreatorInspirationSheet() {
    final CalyxColors c = context.calyx;
    final List<Map<String, String>> trends = <Map<String, String>>[
      <String, String>{
        'title': 'Trending Beat 2027',
        'tag': '#CalyxViral',
        'views': '2.4M videos',
      },
      <String, String>{
        'title': 'Lo-Fi Chill',
        'tag': '#NightVibes',
        'views': '1.1M videos',
      },
      <String, String>{
        'title': 'Qawwali Remix',
        'tag': '#DesiBeat',
        'views': '890K videos',
      },
      <String, String>{
        'title': 'Calyx Anthem',
        'tag': '#LiveCreator',
        'views': '640K videos',
      },
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.lightbulb_rounded, color: Colors.amber),
                    const SizedBox(width: 8),
                    Text(
                      'Creator Inspiration & Trends',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...trends.map((Map<String, String> tr) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: c.accentSoft,
                      child: Icon(Icons.music_note_rounded, color: c.accent),
                    ),
                    title: Text(
                      tr['title']!,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('${tr['tag']} · ${tr['views']}'),
                    trailing: FilledButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _uploadShortVideo(initialSound: tr['title']);
                      },
                      style: FilledButton.styleFrom(backgroundColor: c.accent),
                      child: const Text('Use Sound'),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPrivacySafetySheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController kwCtrl = TextEditingController(
      text: _blockedKeywords,
    );
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(
                  left: 18,
                  right: 18,
                  top: 16,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(Icons.shield_rounded, color: c.accent),
                        const SizedBox(width: 8),
                        Text(
                          'Privacy & Safety',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Private Account'),
                      subtitle: const Text(
                        'Only approved followers can see your videos & live',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _privateAccount,
                      activeColor: c.accent,
                      onChanged: (bool val) {
                        setState(() => _privateAccount = val);
                        setLocal(() {});
                      },
                    ),
                    const Divider(),
                    Text(
                      'Who Can Comment',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <String>['Everyone', 'Friends', 'No one'].map((
                        String opt,
                      ) {
                        return ChoiceChip(
                          label: Text(opt),
                          selected: _whoCanComment == opt,
                          onSelected: (_) {
                            setState(() => _whoCanComment = opt);
                            setLocal(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: kwCtrl,
                      onChanged: (String v) => _blockedKeywords = v,
                      style: TextStyle(color: c.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'Keyword Filter (comma separated)',
                        hintText: 'spam, abuse, link',
                        labelStyle: TextStyle(color: c.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Screen Time Reminder',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: <int>[0, 30, 60, 90].map((int mins) {
                        return ChoiceChip(
                          label: Text(mins == 0 ? 'Off' : '${mins}m'),
                          selected: _screenTimeMinutes == mins,
                          onSelected: (_) {
                            setState(() => _screenTimeMinutes = mins);
                            setLocal(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    if (_blockedCreatorIds.isNotEmpty) ...<Widget>[
                      Text(
                        'Blocked Accounts (${_blockedCreatorIds.length})',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: _blockedCreatorIds.map((String id) {
                          return Chip(
                            label: Text(id, style: const TextStyle(fontSize: 11)),
                            onDeleted: () {
                              setState(() => _blockedCreatorIds.remove(id));
                              setLocal(() {});
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _syncControllersFromUser();
                          setState(() => _editingProfile = true);
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Live Profile & Account'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _confirmDeleteAccount();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.danger,
                          side: BorderSide(color: c.danger.withValues(alpha: 0.5)),
                        ),
                        icon: const Icon(Icons.delete_forever_rounded),
                        label: const Text('Delete Calyx Live Account'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final CalyxColors c = context.calyx;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dCtx) {
        return AlertDialog(
          backgroundColor: c.surface,
          title: const Text('Delete Calyx Live Account?'),
          content: const Text(
            'This will permanently delete your Calyx Live ID, CNIC, mobile & email registration, and log you out. This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dCtx).pop(true),
              style: FilledButton.styleFrom(backgroundColor: c.danger),
              child: const Text('Delete Permanently'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    final bool ok = await widget.store.deleteAccount();
    if (!mounted) return;
    if (ok) {
      setState(() {
        _forceAuthGate = true;
        _enteredHub = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Calyx Live account permanently deleted.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.store.authError ?? 'Could not delete account.',
          ),
        ),
      );
    }
  }

  void _showPlaylistsSheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController plCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Video Playlists & Series',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._playlists.entries.map((MapEntry<String, List<String>> e) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.playlist_play_rounded, color: c.accent),
                      title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${e.value.length} videos'),
                    );
                  }),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: plCtrl,
                          decoration: const InputDecoration(
                            hintText: 'New playlist / series name...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          final String name = plCtrl.text.trim();
                          if (name.isEmpty) return;
                          setState(() => _playlists.putIfAbsent(name, () => <String>[]));
                          plCtrl.clear();
                          setLocal(() {});
                        },
                        style: FilledButton.styleFrom(backgroundColor: c.accent),
                        child: const Text('Create'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showQaSheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController qCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Q&A · Ask Me Anything',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _qaList.length,
                      separatorBuilder: (_, __) => const Divider(),
                      itemBuilder: (_, int i) {
                        final Map<String, String> qa = _qaList[i];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Q (${qa['by']}): ${qa['q']}',
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                            if ((qa['a'] ?? '').isNotEmpty)
                              Text(
                                'A: ${qa['a']}',
                                style: TextStyle(color: c.accent, fontSize: 12.5),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: qCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Ask a question...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          final String q = qCtrl.text.trim();
                          if (q.isEmpty) return;
                          setState(() {
                            _qaList.insert(0, <String, String>{
                              'q': q,
                              'a': 'Thanks for asking! Answering soon.',
                              'by': widget.store.currentUser?.liveUsername ?? '@you',
                            });
                          });
                          qCtrl.clear();
                          setLocal(() {});
                        },
                        style: FilledButton.styleFrom(backgroundColor: c.accent),
                        child: const Text('Ask'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showStorySheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController stCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '24-Hour Stories',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_stories.isEmpty)
                    Text(
                      'No active stories yet. Post one for 24 hours!',
                      style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                    )
                  else
                    ..._stories.map((Map<String, String> st) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: Colors.pinkAccent,
                          child: Icon(Icons.auto_stories_rounded, color: Colors.white, size: 18),
                        ),
                        title: Text(st['text'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${st['author']} · Expires in 24h'),
                      );
                    }),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: stCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Share a 24h story update...',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          final String t = stCtrl.text.trim();
                          if (t.isEmpty) return;
                          setState(() {
                            _stories.insert(0, <String, String>{
                              'author': widget.store.currentUser?.name ?? 'You',
                              'text': t,
                            });
                          });
                          stCtrl.clear();
                          setLocal(() {});
                        },
                        style: FilledButton.styleFrom(backgroundColor: Colors.pinkAccent),
                        child: const Text('Post Story'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showQrScannerSheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController handleCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.qr_code_scanner_rounded, size: 64, color: c.accent),
              const SizedBox(height: 8),
              Text(
                'Scan or Enter Calyx Live QR ID',
                style: TextStyle(color: c.textPrimary, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: handleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Enter @username or QR Code',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    final String id = handleCtrl.text.trim();
                    if (id.isNotEmpty) {
                      setState(() => _followedCreatorIds.add(id));
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Followed $id via QR!')),
                      );
                    }
                  },
                  style: FilledButton.styleFrom(backgroundColor: c.accent),
                  child: const Text('Follow Profile'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final UserAccount? user = widget.store.currentUser;
        if (_showSplash) {
          return Scaffold(
            backgroundColor: c.canvas,
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const _CalyxLiveLogo(size: 84),
                  const SizedBox(height: 16),
                  Text(
                    'CALYX LIVE',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Creator Studio · Short Videos · Live Rooms',
                    style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          );
        }

        if (user == null || _forceAuthGate) {
          return _CalyxLiveAuthGate(
            store: widget.store,
            onAuthenticated: () {
              _syncControllersFromUser();
              final UserAccount? u = widget.store.currentUser;
              setState(() {
                _forceAuthGate = false;
                _enteredHub = u != null && u.liveIdVerified && u.liveProfileReady;
              });
            },
          );
        }

        // Step 2A: OTP Verification if not verified yet
        if (!user.liveIdVerified) {
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              backgroundColor: c.surface,
              title: const Row(
                children: <Widget>[
                  _CalyxLiveLogo(size: 28),
                  SizedBox(width: 8),
                  Text('Create Calyx Live ID'),
                ],
              ),
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Center(child: _CalyxLiveLogo(size: 64)),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      'Verify Your Live ID with OTP',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _otpEmailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Gmail Address',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _otpPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile / Phone Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedRegion,
                    decoration: const InputDecoration(
                      labelText: 'Region',
                      prefixIcon: Icon(Icons.public_rounded),
                    ),
                    items: _regions
                        .map(
                          (String r) => DropdownMenuItem<String>(
                            value: r,
                            child: Text(r),
                          ),
                        )
                        .toList(),
                    onChanged: (String? v) {
                      if (v != null) setState(() => _selectedRegion = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _sendOtp,
                      style: FilledButton.styleFrom(backgroundColor: c.accent),
                      child: Text(
                        _otpSent ? 'Resend OTP' : 'Generate & Send OTP',
                      ),
                    ),
                  ),
                  if (_sentDevOtp != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.accent),
                      ),
                      child: Text(
                        'Your Calyx Live OTP: $_sentDevOtp',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: c.accent,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _otpCodeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Enter 6-Digit OTP',
                        prefixIcon: Icon(Icons.lock_clock_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _verifyOtp,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.pinkAccent,
                        ),
                        child: const Text('Verify OTP & Open ID'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        // Step 2B: Complete / Edit Live Profile
        if (!user.liveProfileReady || _editingProfile) {
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              backgroundColor: c.surface,
              title: Text(
                user.liveProfileReady
                    ? 'Edit Live Profile'
                    : 'Setup Your Live ID',
              ),
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  GestureDetector(
                    onTap: _busy ? null : _pickAvatar,
                    child: Stack(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 44,
                          backgroundColor: c.accentSoft,
                          backgroundImage: _uploadedAvatarUrl != null
                              ? NetworkImage(_uploadedAvatarUrl!)
                              : null,
                          child: _uploadedAvatarUrl == null
                              ? Icon(
                                  Icons.person_rounded,
                                  size: 42,
                                  color: c.accent,
                                )
                              : null,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: c.accent,
                            child: const Icon(
                              Icons.camera_alt_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _usernameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Live ID / Username (@handle)',
                      prefixIcon: Icon(Icons.alternate_email_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email / Gmail',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mobile Number',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Live Account Password',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _bioCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Bio',
                      prefixIcon: Icon(Icons.edit_note_rounded),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: _busy ? null : _saveProfile,
                      style: FilledButton.styleFrom(backgroundColor: c.accent),
                      child: const Text('Save Live ID & Enter'),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Step 2C: Returning User — Logo + Tap ID to Enter
        if (!_enteredHub) {
          final String displayHandle = user.liveUsername.isNotEmpty
              ? user.liveUsername
              : user.handle;
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const _CalyxLiveLogo(size: 76),
                    const SizedBox(height: 12),
                    Text(
                      'CALYX LIVE',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 22),
                    InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => setState(() => _enteredHub = true),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[c.surfaceElevated, c.surface],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: c.accent, width: 1.5),
                        ),
                        child: Row(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: c.accentSoft,
                              backgroundImage:
                                  (user.liveAvatarUrl.isNotEmpty
                                          ? user.liveAvatarUrl
                                          : user.avatarUrl)
                                      .isNotEmpty
                                  ? NetworkImage(
                                      user.liveAvatarUrl.isNotEmpty
                                          ? user.liveAvatarUrl
                                          : user.avatarUrl,
                                    )
                                  : null,
                              child:
                                  (user.liveAvatarUrl.isNotEmpty
                                          ? user.liveAvatarUrl
                                          : user.avatarUrl)
                                      .isEmpty
                                  ? Text(
                                      (user.liveDisplayName.isNotEmpty
                                                  ? user.liveDisplayName
                                                  : user.name)
                                              .isNotEmpty
                                          ? (user.liveDisplayName.isNotEmpty
                                                    ? user.liveDisplayName
                                                    : user.name)[0]
                                                .toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                        color: c.accent,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 22,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Flexible(
                                        child: Text(
                                          user.liveDisplayName.isNotEmpty
                                              ? user.liveDisplayName
                                              : user.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: c.textPrimary,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (user.isVerified)
                                        CalyxVerifiedBadge(
                                          tier: user.verifiedTier,
                                        ),
                                    ],
                                  ),
                                  Text(
                                    '$displayHandle · ${user.liveRegion}',
                                    style: TextStyle(
                                      color: c.accent,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Tap your ID to enter Calyx Live',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              color: c.accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Step 3: Inside Calyx Live Hub (Creator Profile + Short Videos + Go Live)
        final List<LiveShortVideo> videos = widget.store.liveVideos;
        final int totalLikes = videos.fold<int>(
          0,
          (int sum, LiveShortVideo v) => sum + v.likesCount,
        );
        final int totalViews = videos.fold<int>(
          0,
          (int sum, LiveShortVideo v) => sum + v.viewsCount,
        );
        final String displayHandle = user.liveUsername.isNotEmpty
            ? user.liveUsername
            : user.handle;

        final String displayName = user.liveDisplayName.isNotEmpty
            ? user.liveDisplayName
            : user.name;
        final String displayAvatar = user.liveAvatarUrl.isNotEmpty
            ? user.liveAvatarUrl
            : user.avatarUrl;

        void showQrCard() {
          showDialog<void>(
            context: context,
            builder: (BuildContext dCtx) {
              return AlertDialog(
                backgroundColor: c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                title: Row(
                  children: <Widget>[
                    const _CalyxLiveLogo(size: 28),
                    const SizedBox(width: 10),
                    const Text('Your Calyx Live QR'),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.qr_code_2_rounded,
                        size: 130,
                        color: Color(0xFF0A382E),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      displayName,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '$displayHandle · ${user.liveRegion}',
                      style: TextStyle(
                        color: c.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(dCtx).pop(),
                    child: const Text('Close'),
                  ),
                ],
              );
            },
          );
        }

        void showDpSelectionSheet() {
          showModalBottomSheet<void>(
            context: context,
            backgroundColor: c.surface,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            builder: (BuildContext sCtx) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Profile Photo (DP)',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: c.accent.withValues(alpha: 0.16),
                          child: Icon(
                            Icons.photo_library_outlined,
                            color: c.accent,
                          ),
                        ),
                        title: const Text(
                          'Upload Photo from Gallery',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Pick a new DP for your Calyx Live profile',
                        ),
                        onTap: () async {
                          Navigator.of(sCtx).pop();
                          await _pickAvatar();
                          if (mounted && _uploadedAvatarUrl != null) {
                            await widget.store.updateLiveProfile(
                              name: displayName,
                              liveUsername: user.liveUsername.isNotEmpty
                                  ? user.liveUsername
                                  : user.handle,
                              email: user.email,
                              phone: user.phone,
                              region: _selectedRegion,
                              bio: user.liveBio.isNotEmpty
                                  ? user.liveBio
                                  : user.bio,
                              avatarUrl: _uploadedAvatarUrl,
                            );
                          }
                        },
                      ),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.purpleAccent.withValues(
                            alpha: 0.16,
                          ),
                          child: const Icon(
                            Icons.auto_fix_high_rounded,
                            color: Colors.purpleAccent,
                          ),
                        ),
                        title: const Text(
                          'Edit Profile & Bio',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: const Text(
                          'Update name, @handle, bio, and DP',
                        ),
                        onTap: () {
                          Navigator.of(sCtx).pop();
                          _syncControllersFromUser();
                          setState(() => _editingProfile = true);
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        }

        void showCreateActionSheet() {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => _CalyxCreateStudioPage(
                store: widget.store,
                onUploadVideo: _uploadShortVideo,
              ),
            ),
          );
        }

        final List<LiveShortVideo> sortedVideos =
            List<LiveShortVideo>.from(videos)..sort(
              (LiveShortVideo a, LiveShortVideo b) =>
                  (_pinnedVideoIds.contains(b.id) ? 1 : 0) -
                  (_pinnedVideoIds.contains(a.id) ? 1 : 0),
            );
        final List<LiveShortVideo> profileVideos = switch (_profileTab) {
          1 => _privateAccount ? sortedVideos : const <LiveShortVideo>[],
          2 =>
            sortedVideos
                .where((LiveShortVideo v) => _repostedVideoIds.contains(v.id))
                .toList(),
          3 =>
            sortedVideos
                .where((LiveShortVideo v) => _savedVideoIds.contains(v.id))
                .toList(),
          4 => sortedVideos.where((LiveShortVideo v) => v.likedByMe).toList(),
          _ => sortedVideos,
        };

        return Scaffold(
          key: _hubScaffoldKey,
          backgroundColor: c.canvas,
          endDrawer: Drawer(
            backgroundColor: c.surface,
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                children: <Widget>[
                  Text(
                    'Assets',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: const Text(
                      'Wallet',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '🪙 ${user.coins}',
                          style: TextStyle(
                            color: c.accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      showWalletSheet(context, widget.store);
                    },
                  ),
                  const Divider(),
                  const SizedBox(height: 6),
                  Text(
                    'Personal tools',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history_rounded),
                    title: const Text(
                      'Activity center',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() => _hubBottomTab = 3);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.cloud_download_outlined),
                    title: const Text(
                      'Offline videos',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      setState(() {
                        _hubBottomTab = 4;
                        _profileTab = 3;
                      });
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.qr_code_2_rounded),
                    title: const Text(
                      'Your QR code',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      showQrCard();
                    },
                  ),
                  const Divider(),
                  const SizedBox(height: 6),
                  Text(
                    'Creation & business tools',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.monetization_on_outlined),
                    title: const Text(
                      'Monetization & Rewards',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      _showMonetizationHubSheet(user, videos);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.verified_user_outlined),
                    title: const Text(
                      'Account Check',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      _showAccountCheckSheet(user);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lightbulb_outline_rounded),
                    title: Text(
                      'Creator Inspiration${_scheduledVideos.isNotEmpty ? ' · ${_scheduledVideos.length} Scheduled' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      _showCreatorInspirationSheet();
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.storefront_outlined),
                    title: const Text(
                      'Business Suite',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      showWalletSheet(context, widget.store);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.video_settings_outlined),
                    title: const Text(
                      'Calyx Studio',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      showLiveLobbySheet(context, widget.store);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.local_fire_department_outlined),
                    title: const Text(
                      'Promote',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () async {
                      Navigator.of(context).pop();
                      final bool onLive =
                          kIsWeb && Uri.base.path.startsWith('/live');
                      if (!onLive) {
                        await openUrlInNewTab(
                          'https://calyxchat-app.cloud.run/live/',
                        );
                        return;
                      }
                      final bool ok = await triggerPwaInstallPrompt();
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Share https://calyxchat-app.cloud.run/live/ or install Calyx Live from browser menu.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.analytics_outlined),
                    title: const Text(
                      'Creator Analytics',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      _showCreatorAnalyticsSheet(user, videos);
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text(
                      'Settings and privacy',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).pop();
                      _showPrivacySafetySheet();
                    },
                  ),
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.logout_rounded, color: c.danger),
                    title: Text(
                      'Sign Out / Switch Live ID',
                      style: TextStyle(
                        color: c.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () async {
                      Navigator.of(context).pop();
                      await widget.store.logout();
                      if (!mounted) return;
                      setState(() {
                        _forceAuthGate = true;
                        _enteredHub = false;
                      });
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_forever_rounded, color: c.danger),
                    title: Text(
                      'Delete Calyx Live Account',
                      style: TextStyle(
                        color: c.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      _confirmDeleteAccount();
                    },
                  ),
                ],
              ),
            ),
          ),
          appBar: AppBar(
            backgroundColor: c.surface,
            elevation: 0,
            leading: _hubBottomTab == 4
                ? IconButton(
                    tooltip: 'Edit Live Profile',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () {
                      _syncControllersFromUser();
                      setState(() => _editingProfile = true);
                    },
                  )
                : null,
            title: _hubBottomTab == 4
                ? const SizedBox.shrink()
                : Row(
                    children: <Widget>[
                      const _CalyxLiveLogo(size: 24),
                      const SizedBox(width: 8),
                      Text(switch (_hubBottomTab) {
                        0 => 'Calyx Live · Home',
                        1 => 'Friends',
                        3 => 'Inbox & Activity',
                        _ => 'Calyx Live',
                      }, style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
            actions: <Widget>[
              IconButton(
                tooltip: 'Install Calyx Live App',
                icon: Icon(
                  Icons.install_mobile_rounded,
                  color: c.accent,
                  size: 20,
                ),
                onPressed: () async {
                  final bool onLive =
                      kIsWeb && Uri.base.path.startsWith('/live');
                  if (!onLive) {
                    await openUrlInNewTab(
                      'https://calyxchat-app.cloud.run/live/',
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Calyx Live open ho gaya — browser menu se "Install Calyx Live" karein!',
                          ),
                        ),
                      );
                    }
                    return;
                  }
                  final bool ok = await triggerPwaInstallPrompt();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Browser menu (⋮ / Share) se "Add to Home screen / Install app" select karein.',
                        ),
                      ),
                    );
                  }
                },
              ),
              IconButton(
                tooltip: 'Add Friends',
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 22),
                onPressed: () => setState(() => _hubBottomTab = 1),
              ),
              IconButton(
                tooltip: 'Menu',
                icon: const Icon(Icons.menu_rounded, size: 25),
                onPressed: () => _hubScaffoldKey.currentState?.openEndDrawer(),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await Future.wait(<Future<void>>[
                widget.store.refreshLiveVideos(),
                widget.store.refreshLiveRooms(),
              ]);
            },
            child: switch (_hubBottomTab) {
              0 => Builder(
                builder: (BuildContext _) {
                  final String q = _homeSearchQuery.trim().toLowerCase();
                  final List<LiveRoom> filteredRooms = widget.store.liveRooms
                      .where((LiveRoom r) {
                        if (q.isEmpty) return true;
                        return r.title.toLowerCase().contains(q) ||
                            r.hostName.toLowerCase().contains(q);
                      })
                      .toList();
                  final List<LiveShortVideo> filteredVideos = videos.where((
                    LiveShortVideo v,
                  ) {
                    if (q.isNotEmpty) {
                      final bool match =
                          v.title.toLowerCase().contains(q) ||
                          v.userName.toLowerCase().contains(q) ||
                          v.userHandle.toLowerCase().contains(q);
                      if (!match) return false;
                    }
                    if (_homeFeedTab == 'following') {
                      return v.userId == user.id || v.likedByMe;
                    }
                    return true;
                  }).toList();
                  if (_homeFeedTab == 'explore') {
                    filteredVideos.sort(
                      (LiveShortVideo a, LiveShortVideo b) =>
                          (b.viewsCount + b.likesCount) -
                          (a.viewsCount + a.likesCount),
                    );
                  }
                  final String feedLabel = switch (_homeFeedTab) {
                    'following' =>
                      'Following · Short Videos (${filteredVideos.length})',
                    'explore' =>
                      'Explore · Trending (${filteredVideos.length})',
                    _ => 'For You · Short Videos (${filteredVideos.length})',
                  };
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          for (final List<String> tab in const <List<String>>[
                            <String>['following', 'Following'],
                            <String>['for_you', 'For You'],
                            <String>['explore', 'Explore'],
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(tab[1]),
                                selected: _homeFeedTab == tab[0],
                                onSelected: (_) =>
                                    setState(() => _homeFeedTab = tab[0]),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _homeSearchCtrl,
                        onChanged: (String val) =>
                            setState(() => _homeSearchQuery = val),
                        style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'Search creators, #hashtags, or live...',
                          hintStyle: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: c.textSecondary,
                            size: 20,
                          ),
                          suffixIcon: _homeSearchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _homeSearchCtrl.clear();
                                    setState(() => _homeSearchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: c.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: c.cardBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: c.cardBorder),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Live Rooms (${filteredRooms.length})',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () =>
                                showLiveLobbySheet(context, widget.store),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.pinkAccent,
                            ),
                            icon: const Icon(Icons.sensors_rounded, size: 16),
                            label: const Text('Go Live'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (filteredRooms.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Text(
                            'No active live rooms right now. Tap "Go Live" to start yours!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        )
                      else
                        ...filteredRooms.map((LiveRoom r) {
                          return Card(
                            color: c.surface,
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: c.cardBorder),
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.pinkAccent.withValues(
                                  alpha: 0.18,
                                ),
                                child: const Icon(
                                  Icons.podcasts_rounded,
                                  color: Colors.pinkAccent,
                                ),
                              ),
                              title: Text(
                                r.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                '${r.hostName} · ${r.mode.toUpperCase()} · ${r.participantCount} watching',
                              ),
                              trailing: FilledButton(
                                onPressed: () async {
                                  await widget.store.joinLiveRoomById(r.id);
                                  if (context.mounted) {
                                    openActiveLiveRoom(context, widget.store);
                                  }
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: c.accent,
                                ),
                                child: const Text('Join'),
                              ),
                            ),
                          );
                        }),
                      const SizedBox(height: 14),
                      Text(
                        feedLabel,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 4,
                              childAspectRatio: 0.72,
                            ),
                        itemCount: filteredVideos.length,
                        itemBuilder: (BuildContext _, int i) {
                          final LiveShortVideo v = filteredVideos[i];
                          final bool showPlus =
                              v.userId != user.id &&
                              !_followedCreatorIds.contains(v.userId);
                          return InkWell(
                            onTap: () => _openVideoViewer(v),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: <Color>[c.surfaceElevated, c.surface],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                ),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: c.cardBorder),
                              ),
                              child: Stack(
                                children: <Widget>[
                                  Center(
                                    child: Icon(
                                      Icons.play_circle_filled_rounded,
                                      color: c.accent,
                                      size: 36,
                                    ),
                                  ),
                                  Positioned(
                                    top: 6,
                                    left: 6,
                                    child: GestureDetector(
                                      onTap: showPlus
                                          ? () {
                                              setState(() {
                                                _followedCreatorIds.add(
                                                  v.userId,
                                                );
                                              });
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Followed ${v.userName}',
                                                  ),
                                                ),
                                              );
                                            }
                                          : null,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: <Widget>[
                                          CircleAvatar(
                                            radius: 12,
                                            backgroundColor: c.accentSoft,
                                            backgroundImage:
                                                v.userAvatarUrl.isNotEmpty
                                                ? NetworkImage(v.userAvatarUrl)
                                                : null,
                                            child: v.userAvatarUrl.isEmpty
                                                ? Text(
                                                    v.userName.isNotEmpty
                                                        ? v.userName[0]
                                                              .toUpperCase()
                                                        : '?',
                                                    style: TextStyle(
                                                      color: c.accent,
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  )
                                                : null,
                                          ),
                                          if (showPlus)
                                            Positioned(
                                              right: -3,
                                              bottom: -3,
                                              child: Container(
                                                width: 12,
                                                height: 12,
                                                decoration: const BoxDecoration(
                                                  color: Colors.pinkAccent,
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.add_rounded,
                                                  color: Colors.white,
                                                  size: 9,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 6,
                                    right: 6,
                                    bottom: 6,
                                    child: Row(
                                      children: <Widget>[
                                        const Icon(
                                          Icons.play_arrow_outlined,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          '${v.viewsCount}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
              1 => ListView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                children: <Widget>[
                  SizedBox(
                    height: 92,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: GestureDetector(
                            onTap: showCreateActionSheet,
                            child: Column(
                              children: <Widget>[
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: <Widget>[
                                    CircleAvatar(
                                      radius: 28,
                                      backgroundColor: c.accentSoft,
                                      backgroundImage: displayAvatar.isNotEmpty
                                          ? NetworkImage(displayAvatar)
                                          : null,
                                      child: displayAvatar.isEmpty
                                          ? Text(
                                              displayName.isNotEmpty
                                                  ? displayName[0].toUpperCase()
                                                  : '?',
                                              style: TextStyle(
                                                color: c.accent,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            )
                                          : null,
                                    ),
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: Colors.lightBlueAccent,
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: c.canvas,
                                            width: 2,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.add_rounded,
                                          color: Colors.white,
                                          size: 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Create',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ...widget.store.contacts
                            .where((Contact ct) => !ct.isGroup)
                            .map((Contact ct) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Column(
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.all(2.5),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: const LinearGradient(
                                          colors: <Color>[
                                            Color(0xFF06B6D4),
                                            Color(0xFF10B981),
                                          ],
                                        ),
                                      ),
                                      child: CalyxAvatar(
                                        contact: ct,
                                        radius: 26,
                                        showOnlineDot: true,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    SizedBox(
                                      width: 58,
                                      child: Text(
                                        ct.name.split(' ').first,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (videos.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Text(
                        'No friends videos yet. Tap + to post a video!',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: c.textSecondary, fontSize: 13),
                      ),
                    )
                  else
                    ...videos.map((LiveShortVideo v) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 18,
                                backgroundColor: c.accentSoft,
                                backgroundImage: v.userAvatarUrl.isNotEmpty
                                    ? NetworkImage(v.userAvatarUrl)
                                    : null,
                                child: v.userAvatarUrl.isEmpty
                                    ? Text(
                                        v.userName.isNotEmpty
                                            ? v.userName[0].toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          color: c.accent,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      )
                                    : null,
                              ),
                              title: Text(
                                v.userName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: Text(
                                v.userHandle,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                              trailing: Text(
                                '${v.viewsCount} views',
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => _openVideoViewer(v),
                              child: Container(
                                height: 220,
                                width: double.infinity,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      c.surfaceElevated,
                                      c.canvas,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.play_circle_filled_rounded,
                                    color: c.accent,
                                    size: 56,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                              child: Text(
                                v.title,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
              3 => ListView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
                children: <Widget>[
                  SizedBox(
                    height: 88,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(right: 12),
                          child: GestureDetector(
                            onTap: showCreateActionSheet,
                            child: Column(
                              children: <Widget>[
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: <Widget>[
                                    CircleAvatar(
                                      radius: 26,
                                      backgroundColor: c.accentSoft,
                                      backgroundImage: displayAvatar.isNotEmpty
                                          ? NetworkImage(displayAvatar)
                                          : null,
                                      child: displayAvatar.isEmpty
                                          ? Text(
                                              displayName.isNotEmpty
                                                  ? displayName[0].toUpperCase()
                                                  : '?',
                                              style: TextStyle(
                                                color: c.accent,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            )
                                          : null,
                                    ),
                                    Positioned(
                                      right: -2,
                                      bottom: -2,
                                      child: Container(
                                        width: 18,
                                        height: 18,
                                        decoration: const BoxDecoration(
                                          color: Colors.lightBlueAccent,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.add_rounded,
                                          color: Colors.white,
                                          size: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Create',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ...widget.store.contacts
                            .where((Contact ct) => !ct.isGroup)
                            .map((Contact ct) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Column(
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: ct.isOnline
                                              ? Colors.pinkAccent
                                              : c.cardBorder,
                                          width: 2,
                                        ),
                                      ),
                                      child: CalyxAvatar(
                                        contact: ct,
                                        radius: 24,
                                        showOnlineDot: true,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    SizedBox(
                                      width: 56,
                                      child: Text(
                                        ct.name.split(' ').first,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <String>[
                        'All',
                        'Likes',
                        'Comments',
                        'Followers',
                        'Mentions',
                      ].map((String f) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(f, style: const TextStyle(fontSize: 11.5)),
                            selected: _inboxFilter == f,
                            onSelected: (_) => setState(() => _inboxFilter = f),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (_inboxFilter == 'All' ||
                      _inboxFilter == 'Likes' ||
                      _inboxFilter == 'Followers')
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.pinkAccent,
                        child: Icon(Icons.bolt_rounded, color: Colors.white),
                      ),
                      title: const Text(
                        'Activity & new followers',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '$totalLikes likes · $totalViews views on your videos',
                        style: TextStyle(color: c.textSecondary, fontSize: 12),
                      ),
                    trailing: CircleAvatar(
                      radius: 10,
                      backgroundColor: Colors.pinkAccent,
                      child: Text(
                        '${user.followersCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 22,
                      backgroundColor: c.surfaceElevated,
                      child: Icon(
                        Icons.notifications_none_rounded,
                        color: c.textPrimary,
                      ),
                    ),
                    title: const Text(
                      'System notifications',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Coins Balance: 🪙 ${user.coins} · LV ${user.level}',
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                    trailing: TextButton(
                      onPressed: () => showWalletSheet(context, widget.store),
                      child: const Text('Wallet'),
                    ),
                  ),
                  const Divider(),
                  ...widget.store.contacts
                      .where((Contact ct) => !ct.isGroup)
                      .map((Contact ct) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CalyxAvatar(
                            contact: ct,
                            radius: 22,
                            showOnlineDot: true,
                          ),
                          title: Text(
                            ct.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            ct.isOnline ? 'Active now' : ct.lastActiveLabel,
                            style: TextStyle(
                              color: ct.isOnline ? c.accent : c.textSecondary,
                              fontSize: 12,
                              fontWeight: ct.isOnline
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          trailing: IconButton(
                            icon: Icon(
                              Icons.camera_alt_outlined,
                              color: c.textSecondary,
                            ),
                            onPressed: showCreateActionSheet,
                          ),
                          onTap: () {
                            widget.store.selectContactById(ct.id);
                            Navigator.of(context).pop();
                          },
                        );
                      }),
                ],
              ),
              _ => Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Profile Header matching reference screenshot
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      displayName,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  CalyxLevelBadge(
                                    level: user.level,
                                    compact: true,
                                  ),
                                  if (user.isVerified) ...<Widget>[
                                    const SizedBox(width: 4),
                                    CalyxVerifiedBadge(tier: user.verifiedTier),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              InkWell(
                                onTap: showQrCard,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      displayHandle,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Icon(
                                      Icons.qr_code_2_rounded,
                                      size: 16,
                                      color: c.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: <Widget>[
                                  _ProfileCountCol(
                                    value: '${user.friendsCount}',
                                    label: 'Following',
                                  ),
                                  const SizedBox(width: 22),
                                  _ProfileCountCol(
                                    value: '${user.followersCount}',
                                    label: 'Followers',
                                  ),
                                  const SizedBox(width: 22),
                                  _ProfileCountCol(
                                    value: '$totalLikes',
                                    label: 'Likes',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: showDpSelectionSheet,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              CircleAvatar(
                                radius: 42,
                                backgroundColor: c.accentSoft,
                                backgroundImage: displayAvatar.isNotEmpty
                                    ? NetworkImage(displayAvatar)
                                    : null,
                                child: displayAvatar.isEmpty
                                    ? Text(
                                        displayName.isNotEmpty
                                            ? displayName[0].toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          color: c.accent,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 30,
                                        ),
                                      )
                                    : null,
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: c.accent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.canvas,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () {
                            _syncControllersFromUser();
                            setState(() => _editingProfile = true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Text(
                              user.liveBio.isNotEmpty
                                  ? user.liveBio
                                  : '+ Add bio',
                              style: TextStyle(
                                color: user.liveBio.isNotEmpty
                                    ? c.textPrimary
                                    : c.textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () =>
                              showLiveLobbySheet(context, widget.store),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.sensors_rounded,
                                  size: 15,
                                  color: Colors.pinkAccent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Calyx Studio · Go Live',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          ActionChip(
                            avatar: Icon(Icons.playlist_play_rounded, size: 16, color: c.accent),
                            label: Text('Playlists (${_playlists.length})', style: const TextStyle(fontSize: 11.5)),
                            onPressed: _showPlaylistsSheet,
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            avatar: Icon(Icons.question_answer_outlined, size: 15, color: c.accent),
                            label: Text('Q&A (${_qaList.length})', style: const TextStyle(fontSize: 11.5)),
                            onPressed: _showQaSheet,
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            avatar: const Icon(Icons.auto_stories_rounded, size: 15, color: Colors.pinkAccent),
                            label: Text('24h Story (${_stories.length})', style: const TextStyle(fontSize: 11.5)),
                            onPressed: _showStorySheet,
                          ),
                          const SizedBox(width: 6),
                          ActionChip(
                            avatar: Icon(Icons.qr_code_scanner_rounded, size: 15, color: c.accent),
                            label: const Text('Scan QR', style: const TextStyle(fontSize: 11.5)),
                            onPressed: _showQrScannerSheet,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 5 Profile Content Tabs matching screenshot
                    Container(
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: c.cardBorder)),
                      ),
                      child: Row(
                        children: <Widget>[
                          for (final List<dynamic> t in <List<dynamic>>[
                            <dynamic>[0, Icons.grid_on_rounded],
                            <dynamic>[1, Icons.lock_outline_rounded],
                            <dynamic>[2, Icons.repeat_rounded],
                            <dynamic>[3, Icons.bookmark_border_rounded],
                            <dynamic>[4, Icons.favorite_border_rounded],
                          ])
                            Expanded(
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _profileTab = t[0] as int),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: _profileTab == (t[0] as int)
                                            ? c.textPrimary
                                            : Colors.transparent,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  child: Icon(
                                    t[1] as IconData,
                                    size: 21,
                                    color: _profileTab == (t[0] as int)
                                        ? c.textPrimary
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (profileVideos.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Column(
                          children: <Widget>[
                            Icon(
                              Icons.video_library_outlined,
                              size: 38,
                              color: c.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _profileTab == 0
                                  ? 'No short videos yet. Tap + below to upload your first video!'
                                  : 'Nothing in this tab yet.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Expanded(
                        child: GridView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                mainAxisSpacing: 3,
                                crossAxisSpacing: 3,
                                childAspectRatio: 0.72,
                              ),
                          itemCount: profileVideos.length,
                          itemBuilder: (BuildContext _, int i) {
                            final LiveShortVideo v = profileVideos[i];
                            return InkWell(
                              onTap: () => _openVideoViewer(v),
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      c.surfaceElevated,
                                      c.surface,
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Stack(
                                  children: <Widget>[
                                    Center(
                                      child: Icon(
                                        Icons.play_circle_filled_rounded,
                                        color: c.accent,
                                        size: 34,
                                      ),
                                    ),
                                    if (i < 2 && _profileTab == 0)
                                      Positioned(
                                        left: 5,
                                        top: 5,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.pinkAccent,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                          child: const Text(
                                            'Pinned',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                    Positioned(
                                      left: 5,
                                      right: 5,
                                      bottom: 5,
                                      child: Row(
                                        children: <Widget>[
                                          const Icon(
                                            Icons.play_arrow_outlined,
                                            color: Colors.white,
                                            size: 13,
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            '${v.viewsCount}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            },
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: Row(
                children: <Widget>[
                  _HubNavBtn(
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home',
                    selected: _hubBottomTab == 0,
                    onTap: () => setState(() => _hubBottomTab = 0),
                  ),
                  _HubNavBtn(
                    icon: Icons.people_outline_rounded,
                    activeIcon: Icons.people_rounded,
                    label: 'Friends',
                    selected: _hubBottomTab == 1,
                    onTap: () => setState(() => _hubBottomTab = 1),
                  ),
                  Expanded(
                    child: Center(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: showCreateActionSheet,
                        child: Container(
                          width: 44,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: <Color>[
                                c.accent,
                                const Color(0xFFD4AF37),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ),
                  _HubNavBtn(
                    icon: Icons.chat_bubble_outline_rounded,
                    activeIcon: Icons.chat_bubble_rounded,
                    label: 'Inbox',
                    selected: _hubBottomTab == 3,
                    onTap: () => setState(() => _hubBottomTab = 3),
                  ),
                  _HubNavBtn(
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                    label: 'Profile',
                    selected: _hubBottomTab == 4,
                    onTap: () => setState(() => _hubBottomTab = 4),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileCountCol extends StatelessWidget {
  const _ProfileCountCol({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _HubNavBtn extends StatelessWidget {
  const _HubNavBtn({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              selected ? activeIcon : icon,
              size: 22,
              color: selected ? c.textPrimary : c.textSecondary,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalyxLiveLogo extends StatelessWidget {
  const _CalyxLiveLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF111820),
        borderRadius: BorderRadius.circular(size * 0.24),
        border: Border.all(
          color: const Color(0xFF263344),
          width: (size * 0.025).clamp(1.0, 2.5),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF10B981).withValues(alpha: 0.28),
            blurRadius: size * 0.22,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: CustomPaint(
        size: Size(size, size),
        painter: _CalyxLiveOption1Painter(),
      ),
    );
  }
}

class _CalyxLiveOption1Painter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    const LinearGradient grad = LinearGradient(
      colors: <Color>[Color(0xFF10B981), Color(0xFFFBBF24)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final Rect fullRect = Rect.fromLTWH(0, 0, w, h);

    // Bold C arc
    final Paint cPaint = Paint()
      ..shader = grad.createShader(fullRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.11
      ..strokeCap = StrokeCap.round;
    final Rect cRect = Rect.fromCircle(
      center: Offset(w * 0.44, h * 0.50),
      radius: w * 0.25,
    );
    canvas.drawArc(cRect, 0.72, 2 * math.pi - 1.44, false, cPaint);

    // Play triangle
    final Path playPath = Path()
      ..moveTo(w * 0.50, h * 0.37)
      ..lineTo(w * 0.73, h * 0.50)
      ..lineTo(w * 0.50, h * 0.63)
      ..close();
    final Paint playPaint = Paint()
      ..shader = grad.createShader(fullRect)
      ..style = PaintingStyle.fill;
    canvas.drawPath(playPath, playPaint);

    // Broadcast wave arcs
    final Paint wave1 = Paint()
      ..color = const Color(0xFF10B981).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.032).clamp(1.2, 3.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.66, h * 0.50), radius: w * 0.15),
      -0.75,
      1.5,
      false,
      wave1,
    );

    final Paint wave2 = Paint()
      ..color = const Color(0xFFFBBF24).withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.026).clamp(1.0, 2.5)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(w * 0.66, h * 0.50), radius: w * 0.23),
      -0.75,
      1.5,
      false,
      wave2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Expanded(
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Text(
                value,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoActionChip extends StatelessWidget {
  const _VideoActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsStatBox extends StatelessWidget {
  const _AnalyticsStatBox({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.canvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: c.accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CalyxCreateStudioPage extends StatefulWidget {
  const _CalyxCreateStudioPage({
    required this.store,
    required this.onUploadVideo,
  });

  final CalyxStore store;
  final Future<void> Function() onUploadVideo;

  @override
  State<_CalyxCreateStudioPage> createState() => _CalyxCreateStudioPageState();
}

class _CalyxCreateStudioPageState extends State<_CalyxCreateStudioPage> {
  String _bottomMode = 'live'; // 'live' | 'camera' | 'create'
  String _liveSubMode = 'voice'; // 'voice' | 'camera' | 'gaming' | 'studio'
  final TextEditingController _liveTitleCtrl = TextEditingController();
  int _timerSeconds = 0;
  String _speed = '1x';
  bool _starting = false;

  @override
  void dispose() {
    _liveTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _goLive({required String mode}) async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final UserAccount? u = widget.store.currentUser;
      final String liveName =
          (u != null && u.liveDisplayName.isNotEmpty)
              ? u.liveDisplayName
              : (u?.name ?? 'Live');
      final String title = _liveTitleCtrl.text.trim().isNotEmpty
          ? _liveTitleCtrl.text.trim()
          : '$liveName Live Room';
      final LiveRoom? room = await widget.store.createAndEnterLiveRoom(
        title: title,
        mode: mode,
      );
      if (!mounted) return;
      if (room != null) {
        Navigator.of(context).pop();
        openActiveLiveRoom(context, widget.store);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start Live Room')),
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final UserAccount? user = widget.store.currentUser;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Top bar
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
              child: Row(
                children: <Widget>[
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  if (_bottomMode == 'live')
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.card_giftcard_rounded,
                            color: Colors.amber,
                            size: 15,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Scaled LIVE Rewards',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (_bottomMode == 'create')
                    const Text(
                      'CREATE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                    ),
                  const Spacer(),
                  const SizedBox(width: 40),
                ],
              ),
            ),

            // Main Body
            Expanded(
              child: switch (_bottomMode) {
                'create' => _buildCreateTab(c),
                'camera' => _buildCameraTab(c),
                _ => _buildLiveTab(c, user),
              },
            ),

            // Bottom Mode Switcher: LIVE | CAMERA | CREATE
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              color: Colors.black,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (final List<String> m in const <List<String>>[
                    <String>['live', 'LIVE'],
                    <String>['camera', 'CAMERA'],
                    <String>['create', 'CREATE'],
                  ])
                    GestureDetector(
                      onTap: () => setState(() => _bottomMode = m[0]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              m[1],
                              style: TextStyle(
                                color: _bottomMode == m[0]
                                    ? Colors.white
                                    : Colors.white54,
                                fontWeight: _bottomMode == m[0]
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (_bottomMode == m[0])
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateTab(CalyxColors c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: <Widget>[
            _studioToolIcon(Icons.photo_outlined, 'Photo editor', () async {
              Navigator.of(context).pop();
              await widget.onUploadVideo();
            }),
            _studioToolIcon(Icons.auto_awesome_motion, 'AutoCut', () async {
              Navigator.of(context).pop();
              await widget.onUploadVideo();
            }),
            _studioToolIcon(
              Icons.closed_caption_outlined,
              'Captions',
              () async {
                Navigator.of(context).pop();
                await widget.onUploadVideo();
              },
            ),
            _studioToolIcon(Icons.content_cut_rounded, 'Cutout', () async {
              Navigator.of(context).pop();
              await widget.onUploadVideo();
            }),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              flex: 3,
              child: InkWell(
                onTap: () async {
                  Navigator.of(context).pop();
                  await widget.onUploadVideo();
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFFFFF1F2), Color(0xFFECFDF5)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    children: <Widget>[
                      Icon(
                        Icons.add_circle_rounded,
                        color: Colors.black,
                        size: 28,
                      ),
                      SizedBox(height: 4),
                      Text(
                        'New video',
                        style: TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2937),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Column(
                  children: <Widget>[
                    Icon(Icons.folder_outlined, color: Colors.white, size: 26),
                    SizedBox(height: 4),
                    Text(
                      'Drafts',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          'Templates',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
          children: <Widget>[
            _templateCard(
              '2027 New Year',
              '1.7M videos · 1 clip',
              const <Color>[Color(0xFF0EA5E9), Color(0xFF1E3A8A)],
            ),
            _templateCard(
              'Moments of the year',
              '919K videos · 1 clip',
              const <Color>[Color(0xFF065F46), Color(0xFF0F172A)],
            ),
          ],
        ),
      ],
    );
  }

  Widget _templateCard(String title, String sub, List<Color> colors) {
    return InkWell(
      onTap: () async {
        Navigator.of(context).pop();
        await widget.onUploadVideo();
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraTab(CalyxColors c) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.pinkAccent, width: 4),
            color: Colors.white.withValues(alpha: 0.08),
          ),
          child: IconButton(
            icon: const Icon(
              Icons.videocam_rounded,
              color: Colors.white,
              size: 46,
            ),
            onPressed: () async {
              Navigator.of(context).pop();
              await widget.onUploadVideo();
            },
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Tap to Record / Upload Short Video',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            for (final String sp in const <String>['0.5x', '1x', '2x'])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ChoiceChip(
                  label: Text(sp),
                  selected: _speed == sp,
                  onSelected: (_) => setState(() => _speed = sp),
                ),
              ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(
                _timerSeconds == 0 ? 'Timer Off' : '${_timerSeconds}s',
              ),
              selected: _timerSeconds > 0,
              onSelected: (_) => setState(
                () => _timerSeconds = _timerSeconds == 0
                    ? 3
                    : (_timerSeconds == 3 ? 10 : 0),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLiveTab(CalyxColors c, UserAccount? user) {
    return Column(
      children: <Widget>[
        Expanded(
          child: switch (_liveSubMode) {
            'voice' => _buildVoiceLivePreview(c, user),
            'gaming' => _buildGamingLivePreview(c),
            'studio' => _buildLiveStudioPreview(c),
            _ => _buildCameraLivePreview(c),
          },
        ),
        // Bottom Live Sub-mode Bar: Voice chat | Device camera | Mobile gaming | LIVE Studio
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: <Widget>[
              for (final List<dynamic> sub in const <List<dynamic>>[
                <dynamic>['voice', Icons.call_rounded, 'Voice chat'],
                <dynamic>['camera', Icons.videocam_rounded, 'Device camera'],
                <dynamic>[
                  'gaming',
                  Icons.sports_esports_rounded,
                  'Mobile gaming',
                ],
                <dynamic>[
                  'studio',
                  Icons.desktop_windows_rounded,
                  'LIVE Studio',
                ],
              ])
                GestureDetector(
                  onTap: () => setState(() => _liveSubMode = sub[0] as String),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _liveSubMode == sub[0]
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          sub[1] as IconData,
                          size: 14,
                          color: _liveSubMode == sub[0]
                              ? Colors.white
                              : Colors.white54,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          sub[2] as String,
                          style: TextStyle(
                            color: _liveSubMode == sub[0]
                                ? Colors.white
                                : Colors.white54,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVoiceLivePreview(CalyxColors c, UserAccount? user) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: <Widget>[
          const Spacer(),
          GridView.count(
            shrinkWrap: true,
            crossAxisCount: 3,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            children: List<Widget>.generate(9, (int i) {
              return Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: i == 0 ? 0.18 : 0.08),
                  border: i == 0 ? Border.all(color: c.accent, width: 2) : null,
                ),
                child: Center(
                  child: i == 0
                      ? Text(
                          (user?.name ?? 'H')[0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      : const Icon(
                          Icons.person_rounded,
                          color: Colors.white30,
                          size: 28,
                        ),
                ),
              );
            }),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              _studioToolIcon(Icons.settings_outlined, 'Settings', () {}),
              _studioToolIcon(Icons.favorite_border_rounded, 'Fan Club', () {}),
              _studioToolIcon(Icons.poll_outlined, 'Poll', () {}),
              _studioToolIcon(Icons.share_outlined, 'Share', () {}),
              _studioToolIcon(
                Icons.local_fire_department_outlined,
                'Promote',
                () {},
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildTitleAndGoLiveCard(mode: 'voice', buttonLabel: 'Go LIVE'),
        ],
      ),
    );
  }

  Widget _buildCameraLivePreview(CalyxColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: <Widget>[
          const Spacer(),
          Icon(Icons.videocam_rounded, color: c.accent, size: 68),
          const SizedBox(height: 8),
          const Text(
            'Device Camera Ready',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              _studioToolIcon(Icons.flip_camera_ios_outlined, 'Flip', () {}),
              _studioToolIcon(Icons.face_retouching_natural, 'Beautify', () {}),
              _studioToolIcon(Icons.auto_awesome_outlined, 'Effects', () {}),
              _studioToolIcon(Icons.settings_outlined, 'Settings', () {}),
              _studioToolIcon(Icons.share_outlined, 'Share', () {}),
            ],
          ),
          const SizedBox(height: 12),
          _buildTitleAndGoLiveCard(mode: 'video', buttonLabel: 'Go LIVE'),
        ],
      ),
    );
  }

  Widget _buildGamingLivePreview(CalyxColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: <Widget>[
          const Spacer(),
          const Icon(
            Icons.sports_esports_rounded,
            color: Colors.pinkAccent,
            size: 68,
          ),
          const SizedBox(height: 8),
          const Text(
            'Mobile Gaming Live',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              _studioToolIcon(Icons.gamepad_outlined, 'Play Together', () {}),
              _studioToolIcon(Icons.poll_outlined, 'Poll', () {}),
              _studioToolIcon(
                Icons.screen_rotation_rounded,
                'Landscape',
                () {},
              ),
              _studioToolIcon(Icons.camera_alt_outlined, 'Camera', () {}),
              _studioToolIcon(Icons.settings_outlined, 'Settings', () {}),
            ],
          ),
          const SizedBox(height: 12),
          _buildTitleAndGoLiveCard(mode: 'video', buttonLabel: 'Go LIVE'),
        ],
      ),
    );
  }

  Widget _buildLiveStudioPreview(CalyxColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Text(
            'Calyx LIVE Studio',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'Easily create content and stream from desktop OBS / Calyx LIVE Studio with your creator stream key.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _goLive(mode: 'video'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.pinkAccent,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: const Text(
                'Get access & Go LIVE',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitleAndGoLiveCard({
    required String mode,
    required String buttonLabel,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: <Widget>[
          TextField(
            controller: _liveTitleCtrl,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              hintText: 'Add a title...',
              hintStyle: TextStyle(color: Colors.white54),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _starting ? null : () => _goLive(mode: mode),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.pinkAccent,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: Text(
                _starting ? 'Starting...' : buttonLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _studioToolIcon(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: Colors.white, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _CalyxLiveAuthGate extends StatefulWidget {
  const _CalyxLiveAuthGate({
    required this.store,
    required this.onAuthenticated,
  });

  final CalyxStore store;
  final VoidCallback onAuthenticated;

  @override
  State<_CalyxLiveAuthGate> createState() => _CalyxLiveAuthGateState();
}

class _CalyxLiveAuthGateState extends State<_CalyxLiveAuthGate> {
  bool _isSignUp = false;
  bool _busy = false;
  bool _otpSending = false;
  bool _otpSent = false;
  String? _error;
  String? _otpNotice;
  String _selectedRegion = 'Pakistan';

  static const List<String> _regions = <String>[
    'Pakistan',
    'Qatar',
    'UAE',
    'Saudi Arabia',
    'United Kingdom',
    'United States',
    'India',
    'Canada',
    'Other',
  ];

  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _usernameCtrl = TextEditingController();
  final TextEditingController _dobCtrl = TextEditingController();
  final TextEditingController _cnicCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _mobileOtpCtrl = TextEditingController();
  final TextEditingController _emailOtpCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _dobCtrl.dispose();
    _cnicCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _mobileOtpCtrl.dispose();
    _emailOtpCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final DateTime now = DateTime.now();
    final DateTime initial = DateTime(now.year - 20, now.month, now.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1940, 1, 1),
      lastDate: DateTime(now.year - 13, now.month, now.day),
    );
    if (picked == null) return;
    final String y = picked.year.toString().padLeft(4, '0');
    final String m = picked.month.toString().padLeft(2, '0');
    final String d = picked.day.toString().padLeft(2, '0');
    setState(() {
      _dobCtrl.text = '$y-$m-$d';
    });
  }

  Future<void> _sendLiveOtp() async {
    final String phone = _phoneCtrl.text.trim();
    final String email = _emailCtrl.text.trim();
    final String cnic = _cnicCtrl.text.trim();
    if (phone.length < 7) {
      setState(() => _error = 'Please enter a valid mobile number first.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Please enter a valid email address first.');
      return;
    }
    setState(() {
      _otpSending = true;
      _error = null;
      _otpNotice = null;
    });
    final Map<String, String>? res = await widget.store.requestLiveSignupOtp(
      phone: phone,
      email: email,
      cnic: cnic.isEmpty ? null : cnic,
    );
    if (!mounted) return;
    if (res == null) {
      setState(() {
        _otpSending = false;
        _error = widget.store.authError ?? 'Failed to send OTP.';
      });
      return;
    }
    final String mOtp = res['mobileOtp'] ?? '';
    final String eOtp = res['emailOtp'] ?? '';
    setState(() {
      _otpSending = false;
      _otpSent = true;
      _otpNotice = mOtp.isNotEmpty || eOtp.isNotEmpty
          ? 'OTP sent! Mobile OTP: $mOtp  |  Email OTP: $eOtp'
          : 'OTP sent to your mobile number and email address.';
    });
  }

  Future<void> _submit() async {
    final String phone = _phoneCtrl.text.trim();
    final String password = _passwordCtrl.text.trim();
    if (phone.isEmpty || password.isEmpty) {
      setState(() => _error = 'Please enter your mobile/email and password.');
      return;
    }
    if (_isSignUp) {
      final String name = _nameCtrl.text.trim();
      final String dob = _dobCtrl.text.trim();
      final String cnic = _cnicCtrl.text.trim();
      final String email = _emailCtrl.text.trim();
      final String mobileOtp = _mobileOtpCtrl.text.trim();
      final String emailOtp = _emailOtpCtrl.text.trim();
      if (name.length < 2) {
        setState(() => _error = 'Please enter your full name.');
        return;
      }
      if (dob.isEmpty) {
        setState(() => _error = 'Please select your Date of Birth.');
        return;
      }
      if (cnic.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').length < 13) {
        setState(
          () => _error = 'Please enter a valid CNIC (at least 13 digits).',
        );
        return;
      }
      if (email.isEmpty || !email.contains('@')) {
        setState(() => _error = 'Please enter a valid email address.');
        return;
      }
      if (!_otpSent || mobileOtp.length < 4 || emailOtp.length < 4) {
        setState(
          () => _error =
              'Please send and enter both Mobile OTP and Email OTP to verify.',
        );
        return;
      }
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    bool ok = false;
    if (_isSignUp) {
      ok = await widget.store.signUp(
        name: _nameCtrl.text.trim(),
        phone: phone,
        email: _emailCtrl.text.trim(),
        password: password,
        isLiveSignup: true,
        dob: _dobCtrl.text.trim(),
        region: _selectedRegion,
        cnic: _cnicCtrl.text.trim(),
        mobileOtp: _mobileOtpCtrl.text.trim(),
        emailOtp: _emailOtpCtrl.text.trim(),
        liveUsername: _usernameCtrl.text.trim(),
      );
    } else {
      ok = await widget.store.login(phone: phone, password: password);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = ok ? null : (widget.store.authError ?? 'Authentication failed.');
    });
    if (ok) {
      widget.onAuthenticated();
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Center(child: _CalyxLiveLogo(size: 72)),
                  const SizedBox(height: 12),
                  Text(
                    'CALYX LIVE',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isSignUp
                        ? 'Create your verified Calyx Live ID'
                        : 'Sign in to your Calyx Live account',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(height: 20),
                  SegmentedButton<bool>(
                    segments: const <ButtonSegment<bool>>[
                      ButtonSegment<bool>(
                        value: false,
                        label: Text('Sign In'),
                        icon: Icon(Icons.login_rounded, size: 17),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        label: Text('Create Live ID'),
                        icon: Icon(Icons.person_add_alt_1_rounded, size: 17),
                      ),
                    ],
                    selected: <bool>{_isSignUp},
                    onSelectionChanged: (Set<bool> v) {
                      setState(() {
                        _isSignUp = v.first;
                        _error = null;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  if (_isSignUp) ...<Widget>[
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _usernameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Calyx Live Username (@id)',
                        prefixIcon: Icon(Icons.alternate_email_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _dobCtrl,
                            readOnly: true,
                            onTap: _pickDob,
                            decoration: const InputDecoration(
                              labelText: 'Date of Birth',
                              hintText: 'YYYY-MM-DD',
                              prefixIcon: Icon(Icons.cake_outlined),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedRegion,
                            decoration: const InputDecoration(
                              labelText: 'Region',
                              prefixIcon: Icon(Icons.public_rounded),
                            ),
                            items: _regions
                                .map(
                                  (String r) => DropdownMenuItem<String>(
                                    value: r,
                                    child: Text(
                                      r,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (String? v) {
                              if (v != null) {
                                setState(() => _selectedRegion = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _cnicCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'CNIC Number (Unique)',
                        hintText: '35202-1234567-1',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: _isSignUp
                          ? 'Mobile Number (Unique)'
                          : 'Mobile Number or Email',
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                  ),
                  if (_isSignUp) ...<Widget>[
                    const SizedBox(height: 10),
                    TextField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _otpSending ? null : _sendLiveOtp,
                      icon: const Icon(Icons.verified_user_outlined, size: 18),
                      label: Text(
                        _otpSending
                            ? 'Sending OTPs...'
                            : (_otpSent
                                  ? 'Resend Mobile & Email OTP'
                                  : 'Send Mobile & Email OTP'),
                      ),
                    ),
                    if (_otpNotice != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: c.accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _otpNotice!,
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _mobileOtpCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Mobile OTP',
                              prefixIcon: Icon(Icons.sms_outlined),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _emailOtpCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Email OTP',
                              prefixIcon: Icon(Icons.mark_email_read_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: TextStyle(color: c.danger, fontSize: 12.5),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _busy
                          ? 'Please wait...'
                          : (_isSignUp
                                ? 'Verify OTP & Create Live ID'
                                : 'Enter Calyx Live'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

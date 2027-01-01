import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../utils/media_actions.dart';
import 'live_room_screen.dart';

Future<void> openCalyxLiveHub(BuildContext context, CalyxStore store) async {
  await Future.wait(<Future<void>>[
    store.refreshLiveRooms(),
    store.refreshLiveVideos(),
  ]);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CalyxLiveHubScreen(store: store),
    ),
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
  bool _enteredHub = false;
  bool _editingProfile = false;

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
        const SnackBar(content: Text('Please enter valid Gmail and phone number.')),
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
        const SnackBar(content: Text('OTP Verified! Now complete your Live ID profile.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid OTP. Please check and try again.')),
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
        const SnackBar(content: Text('Name and Live Username / ID are required.')),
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

  Future<void> _uploadShortVideo() async {
    final TextEditingController titleCtrl = TextEditingController();
    final String pickerViewId =
        'calyx-video-picker-${DateTime.now().microsecondsSinceEpoch}';
    String fileName = '';
    Uint8List? bytes;
    String? sizeError;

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
                      'Upload Short Video',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pick a short clip (up to 22 MB) and add a caption.',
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
                          final FilePickerResult? res =
                              await FilePicker.platform.pickFiles(
                            type: FileType.video,
                            withData: true,
                          );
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
                            Icon(Icons.check_circle_rounded,
                                color: c.accent, size: 18),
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
                        labelText: 'Video Caption / Title',
                        hintText: 'Write a short caption...',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(false),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: bytes == null
                                ? null
                                : () => Navigator.of(sheetCtx).pop(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                            ),
                            child: const Text('Upload Video'),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Uploading $fileName...')),
      );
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
    final CalyxColors c = context.calyx;
    showDialog<void>(
      context: context,
      builder: (BuildContext dCtx) {
        return AnimatedBuilder(
          animation: widget.store,
          builder: (BuildContext _, __) {
            final LiveShortVideo current = widget.store.liveVideos.firstWhere(
              (LiveShortVideo item) => item.id == v.id,
              orElse: () => v,
            );
            return AlertDialog(
              backgroundColor: c.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      current.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(dCtx).pop(),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    height: 220,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[c.surfaceElevated, c.canvas],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.accent.withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.play_circle_filled_rounded,
                          color: c.accent,
                          size: 60,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${current.userName} (${current.userHandle})',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: <Widget>[
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.store.toggleLiveVideoLike(current.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                current.likedByMe
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                color: const Color(0xFF10B981),
                                size: 22,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${current.likesCount} Likes',
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.visibility_rounded,
                            color: c.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${current.viewsCount} Views',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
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

        if (user == null) {
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(title: const Text('Calyx Live')),
            body: const Center(child: Text('Please sign in first.')),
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
                      child: Text(_otpSent ? 'Resend OTP' : 'Generate & Send OTP'),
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
                user.liveProfileReady ? 'Edit Live Profile' : 'Setup Your Live ID',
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
                              ? Icon(Icons.person_rounded, size: 42, color: c.accent)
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
          final String displayHandle =
              user.liveUsername.isNotEmpty ? user.liveUsername : user.handle;
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
            ),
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
                              backgroundImage: (user.liveAvatarUrl.isNotEmpty
                                      ? user.liveAvatarUrl
                                      : user.avatarUrl)
                                  .isNotEmpty
                                  ? NetworkImage(user.liveAvatarUrl.isNotEmpty
                                      ? user.liveAvatarUrl
                                      : user.avatarUrl)
                                  : null,
                              child: (user.liveAvatarUrl.isNotEmpty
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
                                        CalyxVerifiedBadge(tier: user.verifiedTier),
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
                            Icon(Icons.arrow_forward_ios_rounded, color: c.accent),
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
        final String displayHandle =
            user.liveUsername.isNotEmpty ? user.liveUsername : user.handle;

        return Scaffold(
          backgroundColor: c.canvas,
          appBar: AppBar(
            backgroundColor: c.surface,
            title: const Row(
              children: <Widget>[
                _CalyxLiveLogo(size: 26),
                SizedBox(width: 8),
                Text('Calyx Live'),
              ],
            ),
            actions: <Widget>[
              IconButton(
                tooltip: 'Install Calyx Live App',
                icon: Icon(Icons.install_mobile_rounded, color: c.accent, size: 20),
                onPressed: () async {
                  final bool onLive =
                      kIsWeb && Uri.base.path.startsWith('/live');
                  if (!onLive) {
                    await openUrlInNewTab('https://calyxchat-app.cloud.run/live/');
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
                tooltip: 'Upload Short Video',
                icon: Icon(Icons.video_call_rounded, color: c.accent),
                onPressed: _busy ? null : _uploadShortVideo,
              ),
              IconButton(
                tooltip: 'Edit Live Profile',
                icon: const Icon(Icons.edit_rounded, size: 20),
                onPressed: () {
                  _syncControllersFromUser();
                  setState(() => _editingProfile = true);
                },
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
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: <Widget>[
                // Creator Profile Card + Stats (Friends, Followers, Total Likes, Total Views)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: c.accentSoft,
                            backgroundImage: (user.liveAvatarUrl.isNotEmpty
                                    ? user.liveAvatarUrl
                                    : user.avatarUrl)
                                .isNotEmpty
                                ? NetworkImage(user.liveAvatarUrl.isNotEmpty
                                    ? user.liveAvatarUrl
                                    : user.avatarUrl)
                                : null,
                            child: (user.liveAvatarUrl.isNotEmpty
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
                                      fontSize: 20,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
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
                                      CalyxVerifiedBadge(tier: user.verifiedTier),
                                  ],
                                ),
                                Text(
                                  '$displayHandle · ${user.liveRegion}',
                                  style: TextStyle(
                                    color: c.accent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (user.liveBio.isNotEmpty)
                                  Text(
                                    user.liveBio,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: () => showLiveLobbySheet(context, widget.store),
                            icon: const Icon(Icons.sensors_rounded, size: 16),
                            label: const Text('Go Live'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.pinkAccent,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          _StatPill(
                            label: 'Friends',
                            value: '${user.friendsCount}',
                            icon: Icons.group_rounded,
                            color: c.accent,
                          ),
                          _StatPill(
                            label: 'Followers',
                            value: '${user.followersCount}',
                            icon: Icons.person_add_rounded,
                            color: c.accent,
                          ),
                          _StatPill(
                            label: 'Likes',
                            value: '$totalLikes',
                            icon: Icons.favorite_rounded,
                            color: const Color(0xFF10B981),
                          ),
                          _StatPill(
                            label: 'Views',
                            value: '$totalViews',
                            icon: Icons.visibility_rounded,
                            color: c.textSecondary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Short Videos (${videos.length})',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _uploadShortVideo,
                      icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                      label: const Text('Upload Video'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (videos.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Column(
                      children: <Widget>[
                        Icon(
                          Icons.video_library_outlined,
                          size: 40,
                          color: c.textSecondary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No short videos uploaded yet. Tap "Upload Video" to share your first clip!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                        ),
                      ],
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: videos.length,
                    itemBuilder: (BuildContext _, int i) {
                      final LiveShortVideo v = videos[i];
                      return InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openVideoViewer(v),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: <Color>[c.surfaceElevated, c.surface],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Center(
                                  child: Icon(
                                    Icons.play_circle_filled_rounded,
                                    color: c.accent,
                                    size: 46,
                                  ),
                                ),
                              ),
                              Text(
                                v.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                v.userHandle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: <Widget>[
                                  InkWell(
                                    onTap: () =>
                                        widget.store.toggleLiveVideoLike(v.id),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          v.likedByMe
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: const Color(0xFF10B981),
                                          size: 15,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${v.likesCount}',
                                          style: TextStyle(
                                            color: c.textPrimary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.visibility_rounded,
                                    color: c.textSecondary,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${v.viewsCount}',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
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

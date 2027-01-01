import 'dart:async';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';

import '../utils/media_actions.dart';
import '../utils/temp_path_stub.dart'
    if (dart.library.io) '../utils/temp_path_io.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'call_screen.dart';
import 'contact_info_screen.dart';

class ChatDetailView extends StatefulWidget {
  const ChatDetailView({
    super.key,
    required this.store,
    required this.conversation,
    this.showBackButton = false,
    this.showInspectorToggle = false,
  });

  final CalyxStore store;
  final Conversation conversation;
  final bool showBackButton;
  final bool showInspectorToggle;

  @override
  State<ChatDetailView> createState() => _ChatDetailViewState();
}

class _ChatDetailViewState extends State<ChatDetailView> {
  final TextEditingController _composer = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _typingTimer;
  Timer? _recordTimer;
  bool _sentTypingTrue = false;
  bool _isRecording = false;
  int _recordSeconds = 0;

  ChatMessage? _replyingTo;
  ChatMessage? _editingMessage;
  bool _isSearching = false;
  String _searchQuery = '';
  bool _showEmojiBar = false;
  bool _viewOnceMode = false;
  int _lastMessageCount = 0;
  double _lastViewInsetBottom = 0;

  @override
  void initState() {
    super.initState();
    _lastMessageCount = widget.conversation.messages.length;
    _scrollToBottom(jump: true);
  }

  @override
  void didUpdateWidget(covariant ChatDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversation.id != widget.conversation.id) {
      _lastMessageCount = widget.conversation.messages.length;
      _scrollToBottom(jump: true);
    }
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _recordTimer?.cancel();
    if (_sentTypingTrue) {
      widget.store.sendTyping(widget.conversation.id, false);
    }
    _recorder.dispose();
    _composer.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _startRecording() async {
    if (!widget.store.isAuthenticated ||
        !widget.conversation.id.startsWith('dm_')) {
      widget.store.sendVoiceNote(widget.conversation.id);
      _scrollToBottom();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Encrypted voice note recorded & auto-transcribed'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    try {
      final bool allowed = await _recorder.hasPermission();
      if (!allowed) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Microphone permission denied')),
          );
        }
        return;
      }

      await _recorder.start(
        RecordConfig(encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc),
        path: getTempAudioPath(),
      );
      if (!mounted) return;
      _recordTimer?.cancel();
      setState(() {
        _isRecording = true;
        _recordSeconds = 0;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isRecording) {
          setState(() => _recordSeconds++);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e')),
        );
      }
    }
  }

  Future<void> _cancelRecording() async {
    _recordTimer?.cancel();
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });
    try {
      await _recorder.stop();
    } catch (_) {}
  }

  Future<void> _stopAndSendRecording() async {
    _recordTimer?.cancel();
    final int secs = _recordSeconds;
    setState(() {
      _isRecording = false;
      _recordSeconds = 0;
    });

    try {
      final String? recordedPath = await _recorder.stop();
      if (recordedPath == null || recordedPath.isEmpty) return;

      final XFile audioFile = XFile(recordedPath);
      final Uint8List bytes = await audioFile.readAsBytes();
      if (bytes.isEmpty) return;

      final int mins = secs ~/ 60;
      final int rem = secs % 60;
      final String durationLabel = '$mins:${rem.toString().padLeft(2, '0')}';

      await widget.store.sendVoiceNoteAttachment(
        widget.conversation.id,
        fileName:
            'voice_${DateTime.now().millisecondsSinceEpoch}.${kIsWeb ? 'webm' : 'm4a'}',
        bytes: bytes,
        durationLabel: durationLabel,
        mimeType: kIsWeb ? 'audio/webm' : 'audio/mp4',
      );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send voice note: $e')),
        );
      }
    }
  }

  void _onComposerChanged(String val) {
    final bool hasText = val.trim().isNotEmpty;
    if (hasText && !_sentTypingTrue) {
      _sentTypingTrue = true;
      widget.store.sendTyping(widget.conversation.id, true);
    }
    _typingTimer?.cancel();
    if (hasText) {
      _typingTimer = Timer(const Duration(seconds: 2), () {
        _sentTypingTrue = false;
        widget.store.sendTyping(widget.conversation.id, false);
      });
    } else if (_sentTypingTrue) {
      _sentTypingTrue = false;
      widget.store.sendTyping(widget.conversation.id, false);
    }
  }

  void _send() {
    final String text = _composer.text.trim();
    if (text.isEmpty) return;
    _typingTimer?.cancel();
    if (_sentTypingTrue) {
      _sentTypingTrue = false;
      widget.store.sendTyping(widget.conversation.id, false);
    }
    if (_editingMessage != null) {
      widget.store.editMessage(
        widget.conversation.id,
        _editingMessage!.id,
        text,
      );
      setState(() => _editingMessage = null);
    } else if (_replyingTo != null) {
      widget.store.sendReplyMessage(
        widget.conversation.id,
        text,
        replyTo: _replyingTo!,
      );
      setState(() => _replyingTo = null);
    } else {
      widget.store.sendTextMessage(widget.conversation.id, text);
    }
    _composer.clear();
    _scrollToBottom();
  }

  static const MethodChannel _mediaChannel = MethodChannel('calyxchat/media');

  Future<void> _showLocationDialog() async {
    final CalyxColors c = context.calyx;
    final TextEditingController ctrl = TextEditingController(
      text: 'Fetching current GPS location...',
    );
    bool isLive = false;
    String liveDuration = '15 min';
    bool loadingGps =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDialogState) {
          if (loadingGps) {
            loadingGps = false;
            _mediaChannel
                .invokeMapMethod<String, dynamic>('getCurrentLocation')
                .then((Map<String, dynamic>? loc) {
                  if (!dCtx.mounted) return;
                  if (loc != null && loc['lat'] != null && loc['lng'] != null) {
                    final double lat = (loc['lat'] as num).toDouble();
                    final double lng = (loc['lng'] as num).toDouble();
                    final String mapsUrl =
                        'https://maps.google.com/?q=${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}';
                    setDialogState(() {
                      ctrl.text = isLive
                          ? 'Live Location ($liveDuration)\n$mapsUrl'
                          : 'Current Location\n$mapsUrl';
                    });
                  } else {
                    setDialogState(() {
                      ctrl.text = 'Current Location\nhttps://maps.google.com/';
                    });
                  }
                })
                .catchError((_) {
                  if (!dCtx.mounted) return;
                  setDialogState(() {
                    ctrl.text = 'Current Location\nhttps://maps.google.com/';
                  });
                });
          }

          return AlertDialog(
            backgroundColor: c.surface,
            title: Text(
              'Share Location',
              style: TextStyle(color: c.textPrimary),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Share Live Location',
                    style: TextStyle(color: c.textPrimary, fontSize: 14),
                  ),
                  value: isLive,
                  onChanged: (bool v) {
                    setDialogState(() {
                      isLive = v;
                      final String cur = ctrl.text;
                      final String urlPart = cur.contains('https://')
                          ? cur.substring(cur.indexOf('https://'))
                          : 'https://maps.google.com/';
                      ctrl.text = v
                          ? 'Live Location ($liveDuration)\n$urlPart'
                          : 'Current Location\n$urlPart';
                    });
                  },
                ),
                if (isLive)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: 8,
                      children: <String>['15 min', '1 hour', '8 hours'].map((
                        String dur,
                      ) {
                        return ChoiceChip(
                          label: Text(dur),
                          selected: liveDuration == dur,
                          onSelected: (_) {
                            setDialogState(() {
                              liveDuration = dur;
                              final String cur = ctrl.text;
                              final String urlPart = cur.contains('https://')
                                  ? cur.substring(cur.indexOf('https://'))
                                  : 'https://maps.google.com/';
                              ctrl.text = 'Live Location ($dur)\n$urlPart';
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  style: TextStyle(color: c.textPrimary, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Google Maps Link / Address',
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  final String loc = ctrl.text.trim();
                  if (loc.isNotEmpty) {
                    final bool vo = _viewOnceMode;
                    widget.store.sendLocationMessage(
                      widget.conversation.id,
                      loc,
                      isViewOnce: vo,
                    );
                    if (vo && mounted) setState(() => _viewOnceMode = false);
                    _scrollToBottom();
                  }
                  Navigator.of(ctx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Share'),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showShareContactDialog() async {
    final CalyxColors c = context.calyx;
    final List<Contact> contacts = widget.store.contacts;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Share Contact', style: TextStyle(color: c.textPrimary)),
        content: SizedBox(
          width: 340,
          height: 300,
          child: Column(
            children: <Widget>[
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        try {
                          final Map<String, dynamic>? picked =
                              await _mediaChannel
                                  .invokeMapMethod<String, dynamic>(
                                    'pickPhoneContact',
                                  );
                          if (picked == null || !ctx.mounted) return;
                          final String name =
                              (picked['name'] as String?)?.trim() ?? '';
                          final List<String> phones =
                              (picked['phones'] as List<dynamic>? ??
                                      <dynamic>[])
                                  .map((e) => '$e')
                                  .toList();
                          final List<String> emails =
                              (picked['emails'] as List<dynamic>? ??
                                      <dynamic>[])
                                  .map((e) => '$e')
                                  .toList();
                          final String company =
                              (picked['company'] as String?)?.trim() ?? '';
                          final String title =
                              (picked['title'] as String?)?.trim() ?? '';
                          final String address =
                              (picked['address'] as String?)?.trim() ?? '';

                          final List<String> lines = <String>[];
                          if (phones.isNotEmpty) {
                            lines.add('📞 ${phones.join(', ')}');
                          }
                          if (emails.isNotEmpty) {
                            lines.add('✉️ ${emails.join(', ')}');
                          }
                          if (company.isNotEmpty || title.isNotEmpty) {
                            lines.add(
                              '🏢 ${<String>[title, company].where((s) => s.isNotEmpty).join(' · ')}',
                            );
                          }
                          if (address.isNotEmpty) {
                            lines.add('📍 $address');
                          }

                          final Contact phoneContact = Contact(
                            id: 'phone_${DateTime.now().millisecondsSinceEpoch}',
                            name: name.isNotEmpty ? name : 'Phone Contact',
                            handle: emails.isNotEmpty
                                ? emails.first
                                : (phones.isNotEmpty ? phones.first : ''),
                            phone: phones.isNotEmpty ? phones.first : '',
                            bio: company,
                            statusText: '',
                            avatarAsset: 'assets/avatars/you.jpg',
                            isOnline: false,
                          );
                          final bool vo = _viewOnceMode;
                          widget.store.sendContactCardMessage(
                            widget.conversation.id,
                            phoneContact,
                            fullDetails: lines.isNotEmpty
                                ? lines.join('\n')
                                : phoneContact.phone,
                            isViewOnce: vo,
                          );
                          if (vo && mounted) {
                            setState(() => _viewOnceMode = false);
                          }
                          _scrollToBottom();
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Could not read contact: $e'),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.contacts_rounded),
                      label: const Text('Pick from Phone Contacts'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.accent,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: contacts.isEmpty
                    ? Center(
                        child: Text(
                          'No CalyxChat contacts available.',
                          style: TextStyle(color: c.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        itemCount: contacts.length,
                        itemBuilder: (BuildContext _, int i) {
                          final Contact ct = contacts[i];
                          return ListTile(
                            leading: CalyxAvatar(contact: ct, radius: 18),
                            title: Text(
                              ct.name,
                              style: TextStyle(color: c.textPrimary),
                            ),
                            subtitle: Text(
                              ct.phone.isNotEmpty ? ct.phone : ct.handle,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            onTap: () {
                              final bool vo = _viewOnceMode;
                              widget.store.sendContactCardMessage(
                                widget.conversation.id,
                                ct,
                                isViewOnce: vo,
                              );
                              if (vo && mounted) {
                                setState(() => _viewOnceMode = false);
                              }
                              _scrollToBottom();
                              Navigator.of(ctx).pop();
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreatePollDialog() async {
    final CalyxColors c = context.calyx;
    final TextEditingController qCtrl = TextEditingController();
    final TextEditingController opt1Ctrl = TextEditingController();
    final TextEditingController opt2Ctrl = TextEditingController();
    final TextEditingController opt3Ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Create Poll', style: TextStyle(color: c.textPrimary)),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: qCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'Question'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: opt1Ctrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'Option 1'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: opt2Ctrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'Option 2'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: opt3Ctrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Option 3 (optional)',
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final String q = qCtrl.text.trim();
              final List<String> opts = <String>[
                opt1Ctrl.text.trim(),
                opt2Ctrl.text.trim(),
                opt3Ctrl.text.trim(),
              ].where((s) => s.isNotEmpty).toList();
              if (q.isNotEmpty && opts.length >= 2) {
                final bool vo = _viewOnceMode;
                widget.store.sendPollMessage(
                  widget.conversation.id,
                  q,
                  opts,
                  isViewOnce: vo,
                );
                if (vo && mounted) setState(() => _viewOnceMode = false);
                _scrollToBottom();
                Navigator.of(ctx).pop();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Send Poll'),
          ),
        ],
      ),
    );
    qCtrl.dispose();
    opt1Ctrl.dispose();
    opt2Ctrl.dispose();
    opt3Ctrl.dispose();
  }

  Future<void> _showCreateEventDialog() async {
    final CalyxColors c = context.calyx;
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController locCtrl = TextEditingController();
    DateTime pickedDateTime = DateTime.now().add(const Duration(hours: 1));
    bool addToPhoneCalendar =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    String formatEventDt(DateTime dt) {
      final int hr = dt.hour == 0
          ? 12
          : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
      final String ampm = dt.hour >= 12 ? 'PM' : 'AM';
      final String min = dt.minute.toString().padLeft(2, '0');
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} · $hr:$min $ampm';
    }

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext dCtx, StateSetter setDialogState) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Create Event', style: TextStyle(color: c.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: titleCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'Event Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(
                  labelText: 'Location (optional)',
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.calendar_today_rounded, color: c.accent),
                title: Text(
                  formatEventDt(pickedDateTime),
                  style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                ),
                subtitle: Text(
                  'Tap to change date & time',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5),
                ),
                onTap: () async {
                  final DateTime? date = await showDatePicker(
                    context: dCtx,
                    initialDate: pickedDateTime,
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (date == null || !dCtx.mounted) return;
                  final TimeOfDay? time = await showTimePicker(
                    context: dCtx,
                    initialTime: TimeOfDay.fromDateTime(pickedDateTime),
                  );
                  if (!dCtx.mounted) return;
                  setDialogState(() {
                    pickedDateTime = DateTime(
                      date.year,
                      date.month,
                      date.day,
                      time?.hour ?? pickedDateTime.hour,
                      time?.minute ?? pickedDateTime.minute,
                    );
                  });
                },
              ),
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Add to Phone Calendar',
                    style: TextStyle(color: c.textPrimary, fontSize: 13),
                  ),
                  value: addToPhoneCalendar,
                  onChanged: (bool? v) =>
                      setDialogState(() => addToPhoneCalendar = v ?? false),
                ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final String t = titleCtrl.text.trim();
                if (t.isEmpty) return;
                final String dtLabel = formatEventDt(pickedDateTime);
                final String loc = locCtrl.text.trim();
                final String fullDateLabel = loc.isNotEmpty
                    ? '$dtLabel · $loc'
                    : dtLabel;
                final bool vo = _viewOnceMode;
                widget.store.sendEventMessage(
                  widget.conversation.id,
                  t,
                  fullDateLabel,
                  isViewOnce: vo,
                );
                if (vo && mounted) setState(() => _viewOnceMode = false);
                _scrollToBottom();
                if (addToPhoneCalendar &&
                    !kIsWeb &&
                    defaultTargetPlatform == TargetPlatform.android) {
                  try {
                    await _mediaChannel.invokeMethod<bool>(
                      'addCalendarEvent',
                      <String, dynamic>{
                        'title': t,
                        'location': loc,
                        'beginMillis': pickedDateTime.millisecondsSinceEpoch,
                        'endMillis': pickedDateTime
                            .add(const Duration(hours: 1))
                            .millisecondsSinceEpoch,
                      },
                    );
                  } catch (_) {}
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Create Event'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    locCtrl.dispose();
  }

  Future<void> _pickAndSendAttachment({FileType? directType}) async {
    FileType? chosen = directType;
    String? action;

    if (chosen == null) {
      final CalyxColors c = context.calyx;
      action = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: c.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (BuildContext ctx) {
          return StatefulBuilder(
            builder: (BuildContext bCtx, StateSetter setSheetState) {
              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            'Share in Chat',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const Spacer(),
                          FilterChip(
                            label: const Text('View Once'),
                            selected: _viewOnceMode,
                            onSelected: (bool v) {
                              setSheetState(() {});
                              setState(() => _viewOnceMode = v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      GridView.count(
                        crossAxisCount: 4,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 8,
                        children: <Widget>[
                          _AttachTile(
                            icon: Icons.photo_library_rounded,
                            label: 'Gallery',
                            color: Colors.purpleAccent,
                            onTap: () => Navigator.of(ctx).pop('gallery'),
                          ),
                          _AttachTile(
                            icon: Icons.camera_alt_rounded,
                            label: 'Camera',
                            color: Colors.pinkAccent,
                            onTap: () => Navigator.of(ctx).pop('camera'),
                          ),
                          _AttachTile(
                            icon: Icons.description_rounded,
                            label: 'Document',
                            color: Colors.blueAccent,
                            onTap: () => Navigator.of(ctx).pop('document'),
                          ),
                          _AttachTile(
                            icon: Icons.audiotrack_rounded,
                            label: 'Audio',
                            color: Colors.orangeAccent,
                            onTap: () => Navigator.of(ctx).pop('audio'),
                          ),
                          _AttachTile(
                            icon: Icons.location_on_rounded,
                            label: 'Location',
                            color: Colors.green,
                            onTap: () => Navigator.of(ctx).pop('location'),
                          ),
                          _AttachTile(
                            icon: Icons.person_pin_rounded,
                            label: 'Contact',
                            color: Colors.teal,
                            onTap: () => Navigator.of(ctx).pop('contact'),
                          ),
                          _AttachTile(
                            icon: Icons.poll_rounded,
                            label: 'Poll',
                            color: c.accent,
                            onTap: () => Navigator.of(ctx).pop('poll'),
                          ),
                          _AttachTile(
                            icon: Icons.event_rounded,
                            label: 'Event',
                            color: Colors.indigoAccent,
                            onTap: () => Navigator.of(ctx).pop('event'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );

      if (action == null || !mounted) return;
      if (action == 'location') {
        await _showLocationDialog();
        return;
      } else if (action == 'contact') {
        await _showShareContactDialog();
        return;
      } else if (action == 'poll') {
        await _showCreatePollDialog();
        return;
      } else if (action == 'event') {
        await _showCreateEventDialog();
        return;
      } else if (action == 'gallery' || action == 'camera') {
        chosen = FileType.media;
      } else if (action == 'audio') {
        chosen = FileType.audio;
      } else {
        chosen = FileType.any;
      }
    }

    if (!widget.store.isAuthenticated ||
        !widget.conversation.id.startsWith('dm_')) {
      widget.store.sendSampleAttachment(widget.conversation.id);
      _scrollToBottom();
      return;
    }

    String? fileName;
    Uint8List? bytes;
    String mimeType = 'application/octet-stream';

    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        action != null) {
      final String? method = switch (action) {
        'gallery' => 'pickGallery',
        'camera' => 'captureCamera',
        'document' => 'pickDocument',
        'audio' => 'pickAudio',
        _ => null,
      };
      if (method != null) {
        try {
          final Map<String, dynamic>? res = await _mediaChannel
              .invokeMapMethod<String, dynamic>(method);
          if (res == null) return;
          fileName = res['name'] as String? ?? 'attachment';
          final Object? rawBytes = res['bytes'];
          if (rawBytes is Uint8List) {
            bytes = rawBytes;
          } else if (rawBytes is List<int>) {
            bytes = Uint8List.fromList(rawBytes);
          }
          mimeType = res['mimeType'] as String? ?? mimeType;
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not open $action: $e')),
            );
          }
          return;
        }
      }
    }

    if (bytes == null) {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: chosen,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final PlatformFile file = result.files.first;
      fileName = file.name;
      bytes = file.bytes;
      if ((bytes == null || bytes.isEmpty) &&
          file.path != null &&
          file.path!.isNotEmpty) {
        try {
          bytes = await XFile(file.path!).readAsBytes();
        } catch (_) {}
      }
    }

    if (bytes == null || bytes.isEmpty || fileName == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read selected file')),
        );
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sending $fileName...'),
          duration: const Duration(seconds: 1),
        ),
      );
    }

    try {
      final bool vo = _viewOnceMode;
      await widget.store.sendFileAttachment(
        widget.conversation.id,
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
        isViewOnce: vo,
      );
      if (vo && mounted) setState(() => _viewOnceMode = false);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to send file: $e')));
      }
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final double target = _scrollController.position.maxScrollExtent;
      if (jump) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
      Future<void>.delayed(const Duration(milliseconds: 90), () {
        if (!mounted || !_scrollController.hasClients) return;
        final double updated = _scrollController.position.maxScrollExtent;
        if (updated > _scrollController.offset + 2) {
          _scrollController.animateTo(
            updated,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  void _startCall(BuildContext context, {required bool video}) {
    final Contact contact = widget.conversation.contact;
    widget.store.logCall(contact, isVideo: video, isGroup: contact.isGroup);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CallScreen(
          contact: contact,
          store: widget.store,
          initialMode: contact.isGroup
              ? CallMode.groupVideo
              : (video ? CallMode.video : CallMode.voice),
        ),
      ),
    );
  }

  void _openContactInfo(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContactInfoScreen(
          store: widget.store,
          contact: widget.conversation.contact,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Conversation liveConv =
        widget.store.conversations
            .where((Conversation conv) => conv.id == widget.conversation.id)
            .firstOrNull ??
        widget.conversation;
    final Contact contact = liveConv.contact;
    final List<ChatMessage> messages = liveConv.messages;
    final double viewInsetBottom = MediaQuery.viewInsetsOf(context).bottom;
    if (messages.length != _lastMessageCount) {
      final int prevCount = _lastMessageCount;
      _lastMessageCount = messages.length;
      if (messages.length > prevCount) {
        _scrollToBottom(jump: prevCount == 0);
      }
    }
    if (viewInsetBottom > _lastViewInsetBottom + 20) {
      _scrollToBottom();
    }
    _lastViewInsetBottom = viewInsetBottom;

    return Column(
      children: <Widget>[
        // Top conversation header matching desktop & mobile references
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.cardBorder)),
          ),
          child: Row(
            children: <Widget>[
              if (widget.showBackButton)
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 19,
                    color: c.textPrimary,
                  ),
                ),
              Expanded(
                child: InkWell(
                  onTap: () => _openContactInfo(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                      horizontal: 4,
                    ),
                    child: Row(
                      children: <Widget>[
                        CalyxAvatar(
                          contact: contact,
                          radius: 20,
                          showOnlineDot: true,
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      contact.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15.5,
                                      ),
                                    ),
                                  ),
                                  if (contact.isVerified) ...<Widget>[
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.verified_rounded,
                                      color: c.accent,
                                      size: 16,
                                    ),
                                  ],
                                ],
                              ),
                              Text(
                                widget.store.isTypingIn(widget.conversation.id)
                                    ? 'typing...'
                                    : (contact.isOnline
                                          ? 'Online'
                                          : contact.lastActiveLabel),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color:
                                      (widget.store.isTypingIn(
                                            widget.conversation.id,
                                          ) ||
                                          contact.isOnline)
                                      ? c.accent
                                      : c.textSecondary,
                                  fontSize: 12,
                                  fontWeight:
                                      widget.store.isTypingIn(
                                        widget.conversation.id,
                                      )
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Green HD Call pill matching desktop reference
              InkWell(
                onTap: () => _startCall(context, video: false),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.call_rounded, color: Colors.white, size: 15),
                      SizedBox(width: 5),
                      Text(
                        'HD Call',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: () => _startCall(context, video: true),
                icon: Icon(Icons.videocam_outlined, color: c.textPrimary),
                tooltip: contact.isGroup
                    ? 'HD Group Video Call'
                    : 'HD Video Call',
              ),
              if (widget.showInspectorToggle)
                IconButton(
                  onPressed: widget.store.toggleRightInspector,
                  icon: Icon(
                    widget.store.showRightInspector
                        ? Icons.view_sidebar_rounded
                        : Icons.view_sidebar_outlined,
                    color: c.accent,
                  ),
                  tooltip: 'Toggle Right Panel',
                )
              else
                IconButton(
                  onPressed: () => _openContactInfo(context),
                  icon: Icon(
                    Icons.info_outline_rounded,
                    color: c.textSecondary,
                  ),
                  tooltip: 'Contact Info',
                ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: c.textSecondary),
                tooltip: 'Chat Options',
                color: c.surface,
                onSelected: (String value) => _handleHeaderMenu(context, value),
                itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'info',
                    child: _MenuRow(
                      icon: Icons.person_outline_rounded,
                      label: contact.isGroup ? 'Group info' : 'View contact',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'search',
                    child: _MenuRow(
                      icon: Icons.search_rounded,
                      label: 'Search',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'media',
                    child: _MenuRow(
                      icon: Icons.perm_media_outlined,
                      label: 'Media, links, and docs',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'mute',
                    child: _MenuRow(
                      icon: contact.muted
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                      label: contact.muted
                          ? 'Unmute notifications'
                          : 'Mute notifications',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'disappearing',
                    child: _MenuRow(
                      icon: Icons.timer_outlined,
                      label: 'Disappearing messages',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'wallpaper',
                    child: _MenuRow(
                      icon: Icons.palette_outlined,
                      label: 'Wallpaper & Theme',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'list',
                    child: _MenuRow(
                      icon: Icons.playlist_add_rounded,
                      label: 'Add to list',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'export',
                    child: _MenuRow(
                      icon: Icons.ios_share_rounded,
                      label: 'Export chat',
                      color: c.textPrimary,
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'block',
                    child: _MenuRow(
                      icon: Icons.block_rounded,
                      label: contact.blocked
                          ? 'Unblock ${contact.name.split(' ').first}'
                          : (contact.isGroup ? 'Exit group' : 'Block / Report'),
                      color: Colors.redAccent,
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'clear',
                    child: _MenuRow(
                      icon: Icons.delete_sweep_outlined,
                      label: 'Clear Messages',
                      color: c.textPrimary,
                    ),
                  ),
                  if (!widget.showBackButton)
                    PopupMenuItem<String>(
                      value: 'close',
                      child: _MenuRow(
                        icon: Icons.close_rounded,
                        label: 'Close Chat Window',
                        color: c.textPrimary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        // Browser-style open chat tabs strip
        _OpenChatTabsStrip(
          store: widget.store,
          activeConversationId: liveConv.id,
          onCloseLastMobileTab: widget.showBackButton
              ? () => Navigator.of(context).pop()
              : null,
        ),
        // Inline Search Bar
        if (_isSearching)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(bottom: BorderSide(color: c.cardBorder)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (String v) => setState(() => _searchQuery = v),
                    style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                    decoration: const InputDecoration(
                      hintText: 'Search messages in this chat...',
                      isDense: true,
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _isSearching = false;
                      _searchQuery = '';
                    });
                  },
                  icon: Icon(Icons.close_rounded, color: c.textSecondary),
                ),
              ],
            ),
          ),
        // E2E encrypted banner strip
        if (widget.store.security.e2eEncrypted)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 7),
            color: c.bannerBg.withValues(alpha: 0.72),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.lock_rounded, size: 12, color: c.bannerText),
                  const SizedBox(width: 6),
                  Text(
                    'End-to-End Encrypted · Disappearing: ${widget.conversation.disappearingTimer ?? widget.store.security.disappearingMessages}',
                    style: TextStyle(
                      color: c.bannerText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        // Pinned message banner
        if (widget.conversation.pinnedMessageId != null)
          Builder(
            builder: (BuildContext _) {
              final ChatMessage? pinned = messages
                  .where((m) => m.id == widget.conversation.pinnedMessageId)
                  .firstOrNull;
              if (pinned == null) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(bottom: BorderSide(color: c.cardBorder)),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.push_pin_rounded, size: 15, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pinned: ${pinned.text.isNotEmpty ? pinned.text : (pinned.fileName ?? 'Attachment')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => widget.store.toggleMessagePin(
                        widget.conversation.id,
                        pinned.id,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: c.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        // Messages stream
        Expanded(
          child: Builder(
            builder: (BuildContext context) {
              final List<ChatMessage> visibleMessages =
                  _searchQuery.trim().isEmpty
                  ? messages
                  : messages
                        .where(
                          (m) => m.text.toLowerCase().contains(
                            _searchQuery.trim().toLowerCase(),
                          ),
                        )
                        .toList();
              final String wpId = widget.conversation.wallpaperId ?? 'default';
              final Color? themeBubbleColor =
                  widget.conversation.themeColorValue != null
                  ? Color(widget.conversation.themeColorValue!)
                  : null;
              final _ChatThemePreset? preset = _findThemePreset(wpId);
              final bool hasDoodle = preset?.hasDoodle ?? false;
              return Container(
                decoration: _buildWallpaperDecoration(wpId, c, context.isDark),
                child: CustomPaint(
                  painter: hasDoodle
                      ? _DoodleWallpaperPainter(
                          color: Colors.white.withValues(
                            alpha: context.isDark ? 0.06 : 0.14,
                          ),
                        )
                      : null,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
                    itemCount: visibleMessages.length + 1,
                    itemBuilder: (BuildContext context, int index) {
                      if (index == 0) {
                        return Center(
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceElevated,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _searchQuery.trim().isNotEmpty
                                  ? '${visibleMessages.length} matching messages'
                                  : 'Today',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      }

                      final ChatMessage msg = visibleMessages[index - 1];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _MessageRow(
                          message: msg,
                          myAvatar: widget.store.currentUserAvatar,
                          peerAvatar: widget.conversation.contact.avatarAsset,
                          outgoingOverrideColor: themeBubbleColor,
                          onSwipeReply: () {
                            setState(() {
                              _editingMessage = null;
                              _replyingTo = msg;
                            });
                          },
                          onLongPress: () => _showMessageActions(context, msg),
                          onVotePoll: (String opt) => widget.store.votePoll(
                            widget.conversation.id,
                            msg.id,
                            opt,
                          ),
                          onRsvpEvent: (String status) =>
                              widget.store.rsvpEvent(
                                widget.conversation.id,
                                msg.id,
                                status,
                              ),
                          onOpenViewOnce: () => widget.store.markViewOnceOpened(
                            widget.conversation.id,
                            msg.id,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
        // Group @mention quick strip
        if (contact.isGroup && _composer.text.endsWith('@'))
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            color: c.surface,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: widget.store.contacts
                  .where((ct) => !ct.isGroup)
                  .take(6)
                  .map(
                    (Contact ct) => Padding(
                      padding: const EdgeInsets.only(
                        right: 8,
                        top: 4,
                        bottom: 4,
                      ),
                      child: ActionChip(
                        label: Text('@${ct.name.split(' ').first}'),
                        onPressed: () {
                          final String next =
                              '${_composer.text}${ct.name.split(' ').first} ';
                          _composer.value = TextEditingValue(
                            text: next,
                            selection: TextSelection.collapsed(
                              offset: next.length,
                            ),
                          );
                          setState(() {});
                        },
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        // Quick Emoji & Sticker Strip
        if (_showEmojiBar)
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.cardBorder)),
            ),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children:
                  const <String>[
                    '👍',
                    '❤️',
                    '😂',
                    '😮',
                    '😢',
                    '🙏',
                    '🔥',
                    '🎉',
                    '👏',
                    '💯',
                    '🌿',
                    '✨',
                  ].map((String e) {
                    return IconButton(
                      onPressed: () {
                        final String next = '${_composer.text}$e';
                        _composer.value = TextEditingValue(
                          text: next,
                          selection: TextSelection.collapsed(
                            offset: next.length,
                          ),
                        );
                      },
                      icon: Text(e, style: const TextStyle(fontSize: 20)),
                    );
                  }).toList(),
            ),
          ),
        // Reply / Edit Banner
        if (_replyingTo != null || _editingMessage != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: c.surfaceElevated,
              border: Border(top: BorderSide(color: c.cardBorder)),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  _editingMessage != null
                      ? Icons.edit_rounded
                      : Icons.reply_rounded,
                  size: 16,
                  color: c.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _editingMessage != null
                            ? 'Editing message'
                            : 'Replying to ${_replyingTo!.senderName}',
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        (_editingMessage ?? _replyingTo!).text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _replyingTo = null;
                    _editingMessage = null;
                    _composer.clear();
                  }),
                  icon: Icon(Icons.close_rounded, size: 17, color: c.textMuted),
                ),
              ],
            ),
          ),
        // Bottom message composer bar
        Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          child: SafeArea(
            top: false,
            child: _isRecording
                ? Row(
                    children: <Widget>[
                      IconButton(
                        onPressed: _cancelRecording,
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: c.danger,
                        ),
                        tooltip: 'Cancel recording',
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Recording voice note · ${_recordSeconds ~/ 60}:${(_recordSeconds % 60).toString().padLeft(2, '0')}',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: _stopAndSendRecording,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        icon: const Icon(Icons.send_rounded, size: 17),
                        label: const Text('Send'),
                      ),
                    ],
                  )
                : Row(
                    children: <Widget>[
                      IconButton(
                        onPressed: () =>
                            setState(() => _showEmojiBar = !_showEmojiBar),
                        icon: Icon(
                          _showEmojiBar
                              ? Icons.keyboard_rounded
                              : Icons.emoji_emotions_outlined,
                          color: c.textSecondary,
                        ),
                        tooltip: 'Emoji & Stickers',
                      ),
                      IconButton(
                        onPressed: _pickAndSendAttachment,
                        icon: Icon(
                          Icons.attach_file_rounded,
                          color: c.textSecondary,
                        ),
                        tooltip: 'Attachments, Polls, Events, Location',
                      ),
                      IconButton(
                        onPressed: () =>
                            _pickAndSendAttachment(directType: FileType.media),
                        icon: Icon(
                          Icons.camera_alt_outlined,
                          color: c.textSecondary,
                        ),
                        tooltip: 'Camera / Media',
                      ),
                      Expanded(
                        child: TextField(
                          controller: _composer,
                          textInputAction: TextInputAction.send,
                          onChanged: (String v) {
                            _onComposerChanged(v);
                            if (contact.isGroup) setState(() {});
                          },
                          onSubmitted: (_) => _send(),
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14.5,
                          ),
                          decoration: InputDecoration(
                            hintText: contact.isGroup
                                ? 'Message ${contact.name} (type @ to mention)...'
                                : 'Type message to ${contact.name.split(' ').first}...',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(color: c.cardBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide(
                                color: c.accent,
                                width: 1.3,
                              ),
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _startRecording,
                        icon: Icon(Icons.mic_none_rounded, color: c.accent),
                        tooltip: 'Record voice note',
                      ),
                      InkWell(
                        onTap: _send,
                        borderRadius: BorderRadius.circular(22),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: c.accent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleHeaderMenu(BuildContext context, String value) async {
    final CalyxColors c = context.calyx;
    final Contact contact = widget.conversation.contact;
    switch (value) {
      case 'info':
        _openContactInfo(context);
      case 'search':
        setState(() => _isSearching = !_isSearching);
      case 'media':
        await _showMediaLinksDocsDialog(context);
      case 'mute':
        if (contact.muted) {
          widget.store.setConversationMute(
            widget.conversation.id,
            muted: false,
          );
        } else {
          await _showMuteDialog(context);
        }
      case 'disappearing':
        await _showDisappearingDialog(context);
      case 'wallpaper':
        await _showWallpaperThemeDialog(context);
      case 'list':
        await _showAddToListDialog(context);
      case 'export':
        final String text = widget.store.exportConversationText(
          widget.conversation.id,
        );
        await Clipboard.setData(ClipboardData(text: text));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Chat exported to clipboard')),
        );
      case 'block':
        widget.store.toggleBlockContact(contact.id);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              contact.blocked
                  ? '${contact.name} unblocked'
                  : (contact.isGroup
                        ? 'Left group ${contact.name}'
                        : '${contact.name} blocked'),
            ),
          ),
        );
      case 'clear':
        final bool? confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => AlertDialog(
            backgroundColor: c.surface,
            title: Text(
              'Clear Chat Messages?',
              style: TextStyle(color: c.textPrimary),
            ),
            content: Text(
              'This will clear all messages in this chat window.',
              style: TextStyle(color: c.textSecondary),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Clear'),
              ),
            ],
          ),
        );
        if (confirmed == true) {
          await widget.store.clearConversationMessages(widget.conversation.id);
        }
      case 'close':
        widget.store.closeActiveConversation();
        if (widget.showBackButton && context.mounted) {
          Navigator.of(context).maybePop();
        }
    }
  }

  Future<void> _showMediaLinksDocsDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final List<ChatMessage> msgs = widget.conversation.messages;
    final List<ChatMessage> media = msgs
        .where(
          (m) => m.type == MessageType.image || m.type == MessageType.video,
        )
        .toList();
    final List<ChatMessage> docs = msgs
        .where(
          (m) => m.type == MessageType.file || m.type == MessageType.voiceNote,
        )
        .toList();
    final List<ChatMessage> links = msgs
        .where((m) => m.text.contains('http://') || m.text.contains('https://'))
        .toList();

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => DefaultTabController(
        length: 3,
        child: AlertDialog(
          backgroundColor: c.surface,
          title: Text(
            'Media, Links & Docs',
            style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700),
          ),
          content: SizedBox(
            width: 380,
            height: 320,
            child: Column(
              children: <Widget>[
                TabBar(
                  labelColor: c.accent,
                  unselectedLabelColor: c.textSecondary,
                  tabs: <Widget>[
                    Tab(text: 'Media (${media.length})'),
                    Tab(text: 'Docs (${docs.length})'),
                    Tab(text: 'Links (${links.length})'),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    children: <Widget>[
                      _SharedListTab(items: media, emptyText: 'No media yet'),
                      _SharedListTab(items: docs, emptyText: 'No docs yet'),
                      _SharedListTab(items: links, emptyText: 'No links yet'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMuteDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        backgroundColor: c.surface,
        title: Text(
          'Mute Notifications',
          style: TextStyle(color: c.textPrimary),
        ),
        children: <String>['8 Hours', '1 Week', 'Always'].map((String dur) {
          return SimpleDialogOption(
            onPressed: () {
              widget.store.setConversationMute(
                widget.conversation.id,
                muted: true,
                label: dur,
              );
              Navigator.of(ctx).pop();
            },
            child: Text(dur, style: TextStyle(color: c.textPrimary)),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _showDisappearingDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        backgroundColor: c.surface,
        title: Text(
          'Disappearing Messages',
          style: TextStyle(color: c.textPrimary),
        ),
        children: <String>['Off', '24 Hours', '7 Days', '90 Days'].map((
          String t,
        ) {
          return SimpleDialogOption(
            onPressed: () {
              widget.store.setConversationDisappearingTimer(
                widget.conversation.id,
                t,
              );
              Navigator.of(ctx).pop();
            },
            child: Text(t, style: TextStyle(color: c.textPrimary)),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _showWallpaperThemeDialog(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _ChatThemeStudioPage(
          store: widget.store,
          conversationId: widget.conversation.id,
        ),
      ),
    );
  }

  Future<void> _showAddToListDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => SimpleDialog(
        backgroundColor: c.surface,
        title: Text('Add to List', style: TextStyle(color: c.textPrimary)),
        children: <String>['Work', 'Family', 'Friends', 'VIP'].map((String l) {
          return SimpleDialogOption(
            onPressed: () {
              widget.store.setContactCustomList(
                widget.conversation.contact.id,
                l,
              );
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('Added to $l list')));
            },
            child: Text(l, style: TextStyle(color: c.textPrimary)),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _showMessageActions(
    BuildContext context,
    ChatMessage msg,
  ) async {
    final CalyxColors c = context.calyx;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: const <String>['👍', '❤️', '😂', '😮', '😢', '🙏']
                      .map(
                        (String emoji) => InkWell(
                          onTap: () {
                            widget.store.toggleMessageReaction(
                              widget.conversation.id,
                              msg.id,
                              emoji,
                            );
                            Navigator.of(ctx).pop();
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const Divider(),
                ListTile(
                  leading: Icon(Icons.reply_rounded, color: c.textPrimary),
                  title: Text('Reply', style: TextStyle(color: c.textPrimary)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() {
                      _editingMessage = null;
                      _replyingTo = msg;
                    });
                  },
                ),
                if (widget.conversation.contact.isGroup && !msg.isMe)
                  ListTile(
                    leading: Icon(
                      Icons.reply_all_rounded,
                      color: c.textPrimary,
                    ),
                    title: Text(
                      'Reply Privately',
                      style: TextStyle(color: c.textPrimary),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Private reply to ${msg.senderName} ready',
                          ),
                        ),
                      );
                    },
                  ),
                ListTile(
                  leading: Icon(Icons.forward_rounded, color: c.textPrimary),
                  title: Text(
                    'Forward',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showForwardDialog(context, msg);
                  },
                ),
                if (msg.text.isNotEmpty)
                  ListTile(
                    leading: Icon(Icons.copy_rounded, color: c.textPrimary),
                    title: Text('Copy', style: TextStyle(color: c.textPrimary)),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: msg.text));
                      Navigator.of(ctx).pop();
                    },
                  ),
                ListTile(
                  leading: Icon(Icons.push_pin_outlined, color: c.textPrimary),
                  title: Text(
                    msg.isPinned ? 'Unpin' : 'Pin',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  onTap: () {
                    widget.store.toggleMessagePin(
                      widget.conversation.id,
                      msg.id,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
                ListTile(
                  leading: Icon(
                    msg.isStarred
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: c.accent,
                  ),
                  title: Text(
                    msg.isStarred ? 'Unstar' : 'Star',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  onTap: () {
                    widget.store.toggleMessageStar(
                      widget.conversation.id,
                      msg.id,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
                if (msg.isMe && msg.type == MessageType.text)
                  ListTile(
                    leading: Icon(Icons.edit_outlined, color: c.textPrimary),
                    title: Text('Edit', style: TextStyle(color: c.textPrimary)),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _replyingTo = null;
                        _editingMessage = msg;
                        _composer.text = msg.text;
                      });
                    },
                  ),
                ListTile(
                  leading: const Icon(
                    Icons.info_outline_rounded,
                    color: Colors.blueAccent,
                  ),
                  title: Text('Info', style: TextStyle(color: c.textPrimary)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showMessageInfoDialog(context, msg);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    'Delete',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () {
                    widget.store.deleteMessage(
                      widget.conversation.id,
                      msg.id,
                      forEveryone: msg.isMe,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showForwardDialog(BuildContext context, ChatMessage msg) async {
    final CalyxColors c = context.calyx;
    final List<Conversation> targets = widget.store.conversations
        .where((conv) => conv.id != widget.conversation.id)
        .toList();
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Forward to...', style: TextStyle(color: c.textPrimary)),
        content: SizedBox(
          width: 320,
          height: 220,
          child: targets.isEmpty
              ? Center(
                  child: Text(
                    'No other conversations available.',
                    style: TextStyle(color: c.textSecondary),
                  ),
                )
              : ListView.builder(
                  itemCount: targets.length,
                  itemBuilder: (BuildContext _, int i) {
                    final Conversation conv = targets[i];
                    return ListTile(
                      leading: CalyxAvatar(contact: conv.contact, radius: 18),
                      title: Text(
                        conv.contact.name,
                        style: TextStyle(color: c.textPrimary),
                      ),
                      onTap: () {
                        widget.store.forwardMessage(conv.id, msg);
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Forwarded to ${conv.contact.name}'),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }

  Future<void> _showMessageInfoDialog(
    BuildContext context,
    ChatMessage msg,
  ) async {
    final CalyxColors c = context.calyx;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Message Info', style: TextStyle(color: c.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Delivered: ${msg.timestamp}',
              style: TextStyle(color: c.textPrimary),
            ),
            const SizedBox(height: 6),
            Text(
              'Read: ${msg.isRead ? msg.timestamp : 'Pending'}',
              style: TextStyle(color: c.textSecondary),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(color: color)),
      ],
    );
  }
}

class _AttachTile extends StatelessWidget {
  const _AttachTile({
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
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CircleAvatar(
            radius: 22,
            backgroundColor: color.withValues(alpha: 0.16),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(color: c.textPrimary, fontSize: 11.5)),
        ],
      ),
    );
  }
}

class _SharedListTab extends StatelessWidget {
  const _SharedListTab({required this.items, required this.emptyText});

  final List<ChatMessage> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    if (items.isEmpty) {
      return Center(
        child: Text(emptyText, style: TextStyle(color: c.textSecondary)),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (BuildContext _, int i) {
        final ChatMessage m = items[i];
        return ListTile(
          dense: true,
          title: Text(
            m.fileName ?? m.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c.textPrimary),
          ),
          subtitle: Text(
            '${m.senderName} · ${m.timestamp}',
            style: TextStyle(color: c.textSecondary, fontSize: 11.5),
          ),
        );
      },
    );
  }
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({
    required this.message,
    this.myAvatar = 'assets/avatars/you.jpg',
    this.peerAvatar = 'assets/avatars/elena.jpg',
    this.outgoingOverrideColor,
    this.onSwipeReply,
    this.onLongPress,
    this.onVotePoll,
    this.onRsvpEvent,
    this.onOpenViewOnce,
  });

  final ChatMessage message;
  final String myAvatar;
  final String peerAvatar;
  final Color? outgoingOverrideColor;
  final VoidCallback? onSwipeReply;
  final VoidCallback? onLongPress;
  final void Function(String option)? onVotePoll;
  final void Function(String status)? onRsvpEvent;
  final VoidCallback? onOpenViewOnce;

  Widget _buildMessageAvatar(String src, {required String fallbackAsset}) {
    final Widget fallback = CircleAvatar(
      radius: 14,
      backgroundColor: const Color(0xFF1E6091).withValues(alpha: 0.2),
      child: Image.asset(
        fallbackAsset,
        width: 28,
        height: 28,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.person_rounded, size: 16, color: Colors.white70),
      ),
    );
    if (src.isEmpty) return ClipOval(child: fallback);
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return ClipOval(
        child: Image.network(
          src,
          width: 28,
          height: 28,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => ClipOval(child: fallback),
        ),
      );
    }
    return ClipOval(
      child: Image.asset(
        src,
        width: 28,
        height: 28,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => ClipOval(child: fallback),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool isMe = message.isMe;
    final Color bubbleColor = isMe
        ? (outgoingOverrideColor ?? c.outgoingBubble)
        : c.incomingBubble;

    Widget bubble;
    switch (message.type) {
      case MessageType.voiceNote:
        bubble = VoiceNoteBubble(message: message);
      case MessageType.file:
      case MessageType.image:
      case MessageType.video:
        bubble = _MediaAttachmentBubble(message: message);
      case MessageType.poll:
        bubble = Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.circular(16),
            border: isMe ? null : Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '📊 ${message.text}',
                style: TextStyle(
                  color: isMe ? c.outgoingText : c.incomingText,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 8),
              ...message.pollOptions.map((String opt) {
                final int votes = message.pollVotes[opt] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () => onVotePoll?.call(opt),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              opt,
                              style: TextStyle(
                                color: isMe ? c.outgoingText : c.incomingText,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            '$votes',
                            style: TextStyle(
                              color: isMe ? c.outgoingText : c.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      case MessageType.event:
        bubble = Container(
          constraints: const BoxConstraints(maxWidth: 340),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.circular(16),
            border: isMe ? null : Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '📅 ${message.text}',
                style: TextStyle(
                  color: isMe ? c.outgoingText : c.incomingText,
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message.eventDateTime ?? '',
                style: TextStyle(
                  color: isMe
                      ? c.outgoingText.withValues(alpha: 0.8)
                      : c.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: <String>['Going', 'Maybe', "Can't Go"].map((
                  String s,
                ) {
                  final bool selected = message.eventRsvpStatus == s;
                  return ChoiceChip(
                    label: Text(s, style: const TextStyle(fontSize: 11.5)),
                    selected: selected,
                    onSelected: (_) => onRsvpEvent?.call(s),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      case MessageType.location:
        final String locText = message.locationLabel ?? message.text;
        final int urlStart = locText.indexOf('https://');
        final String? mapsUrl = urlStart != -1
            ? locText.substring(urlStart).trim()
            : null;
        bubble = InkWell(
          onTap: mapsUrl == null
              ? null
              : () {
                  if (kIsWeb) {
                    openUrlInNewTab(mapsUrl);
                  } else if (defaultTargetPlatform == TargetPlatform.android) {
                    const MethodChannel('calyxchat/media').invokeMethod<bool>(
                      'openUrl',
                      <String, dynamic>{'url': mapsUrl},
                    );
                  } else {
                    openUrlInNewTab(mapsUrl);
                  }
                },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(16),
              border: isMe ? null : Border.all(color: c.cardBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.location_on_rounded, color: Colors.redAccent),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        locText,
                        style: TextStyle(
                          color: isMe ? c.outgoingText : c.incomingText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (mapsUrl != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Tap to open in Google Maps',
                            style: TextStyle(
                              color: isMe
                                  ? c.outgoingText.withValues(alpha: 0.85)
                                  : c.accent,
                              fontSize: 11.5,
                              decoration: TextDecoration.underline,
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
      case MessageType.contactCard:
        bubble = Container(
          constraints: const BoxConstraints(maxWidth: 320),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.circular(16),
            border: isMe ? null : Border.all(color: c.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircleAvatar(
                radius: 16,
                child: Icon(Icons.person_rounded, size: 18),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    message.sharedContactName ?? message.text,
                    style: TextStyle(
                      color: isMe ? c.outgoingText : c.incomingText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    message.sharedContactPhone ?? '',
                    style: TextStyle(
                      color: isMe
                          ? c.outgoingText.withValues(alpha: 0.78)
                          : c.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      case MessageType.text:
        bubble = Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMe ? 18 : 5),
              bottomRight: Radius.circular(isMe ? 5 : 18),
            ),
            border: isMe ? null : Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              if (message.replyToText != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border(left: BorderSide(color: c.accent, width: 3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        message.replyToSender ?? '',
                        style: TextStyle(
                          color: c.accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        message.replyToText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isMe
                              ? c.outgoingText.withValues(alpha: 0.85)
                              : c.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                message.text,
                style: TextStyle(
                  color: isMe ? c.outgoingText : c.incomingText,
                  fontSize: 14.5,
                  height: 1.38,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (message.isStarred) ...<Widget>[
                    Icon(
                      Icons.star_rounded,
                      size: 12,
                      color: isMe ? Colors.amberAccent : c.accent,
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (message.isEdited) ...<Widget>[
                    Text(
                      'Edited · ',
                      style: TextStyle(
                        color: isMe
                            ? c.outgoingText.withValues(alpha: 0.7)
                            : c.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                  Text(
                    message.timestamp,
                    style: TextStyle(
                      color: isMe
                          ? c.outgoingText.withValues(alpha: 0.72)
                          : c.textMuted,
                      fontSize: 10.5,
                    ),
                  ),
                  if (isMe) ...<Widget>[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.done_all_rounded,
                      size: 14,
                      color: message.isRead
                          ? const Color(0xFF86EFAC)
                          : c.outgoingText.withValues(alpha: 0.6),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
    }

    if (message.isViewOnce) {
      final Widget innerBubble = bubble;
      bubble = InkWell(
        onTap: message.viewOnceOpened
            ? null
            : () async {
                await showDialog<void>(
                  context: context,
                  builder: (BuildContext dCtx) => AlertDialog(
                    backgroundColor: c.surface,
                    title: Row(
                      children: <Widget>[
                        Icon(Icons.looks_one_rounded, color: c.accent),
                        const SizedBox(width: 8),
                        Text(
                          'View Once',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ],
                    ),
                    content: SingleChildScrollView(child: innerBubble),
                    actions: <Widget>[
                      TextButton(
                        onPressed: () => Navigator.of(dCtx).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                );
                onOpenViewOnce?.call();
              },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: message.viewOnceOpened
                  ? c.cardBorder
                  : c.accent.withValues(alpha: 0.65),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                message.viewOnceOpened
                    ? Icons.lock_open_rounded
                    : Icons.looks_one_rounded,
                color: message.viewOnceOpened
                    ? c.textMuted
                    : (isMe ? Colors.white : c.accent),
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  message.viewOnceOpened
                      ? 'Opened · View Once'
                      : 'View Once · Tap to view',
                  style: TextStyle(
                    color: message.viewOnceOpened
                        ? c.textMuted
                        : (isMe ? c.outgoingText : c.incomingText),
                    fontWeight: FontWeight.w600,
                    fontStyle: message.viewOnceOpened
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: onLongPress,
      onHorizontalDragEnd: (DragEndDetails details) {
        if ((details.primaryVelocity ?? 0) > 250) {
          onSwipeReply?.call();
        }
      },
      child: Column(
        crossAxisAlignment: isMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            mainAxisAlignment: isMe
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              if (!isMe) ...<Widget>[
                _buildMessageAvatar(
                  message.senderAvatar.isNotEmpty
                      ? message.senderAvatar
                      : peerAvatar,
                  fallbackAsset: peerAvatar.startsWith('assets/')
                      ? peerAvatar
                      : 'assets/avatars/elena.jpg',
                ),
                const SizedBox(width: 8),
              ],
              Flexible(child: bubble),
              if (isMe) ...<Widget>[
                const SizedBox(width: 8),
                _buildMessageAvatar(
                  myAvatar.isNotEmpty
                      ? myAvatar
                      : (message.senderAvatar.isNotEmpty
                            ? message.senderAvatar
                            : 'assets/avatars/you.jpg'),
                  fallbackAsset: 'assets/avatars/you.jpg',
                ),
              ],
            ],
          ),
          if (message.reactions.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                top: 3,
                left: isMe ? 0 : 36,
                right: isMe ? 36 : 0,
              ),
              child: Wrap(
                spacing: 4,
                children: message.reactions.entries.map((e) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Text(
                      '${e.key} ${e.value}',
                      style: TextStyle(color: c.textPrimary, fontSize: 11),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

class _MediaAttachmentBubble extends StatelessWidget {
  const _MediaAttachmentBubble({required this.message});

  final ChatMessage message;

  Future<void> _download(BuildContext context) async {
    final String? url = message.fileUrl;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${message.fileName ?? 'attachment'}')),
      );
      return;
    }
    final bool ok = await downloadFileUrl(url, fileName: message.fileName);
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Downloading ${message.fileName ?? 'file'}...'),
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      await Clipboard.setData(ClipboardData(text: url));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Download link copied to clipboard')),
      );
    }
  }

  void _openPreview(BuildContext context) {
    final CalyxColors c = context.calyx;
    final String? url = message.fileUrl;
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved ${message.fileName ?? 'attachment'}')),
      );
      return;
    }

    if (message.type == MessageType.image) {
      showDialog<void>(
        context: context,
        builder: (BuildContext ctx) {
          return Dialog(
            backgroundColor: Colors.black,
            insetPadding: const EdgeInsets.all(16),
            child: Stack(
              children: <Widget>[
                InteractiveViewer(
                  child: Center(child: Image.network(url, fit: BoxFit.contain)),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton.filled(
                        onPressed: () =>
                            downloadFileUrl(url, fileName: message.fileName),
                        icon: const Icon(
                          Icons.download_rounded,
                          color: Colors.white,
                        ),
                        tooltip: 'Download Photo',
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        onPressed: () => openUrlInNewTab(url),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          color: Colors.white,
                        ),
                        tooltip: 'Open in New Tab',
                      ),
                      const SizedBox(width: 6),
                      IconButton.filled(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
      return;
    }

    if (message.type == MessageType.video) {
      showDialog<void>(
        context: context,
        builder: (BuildContext ctx) => _VideoPlayerDialog(
          url: url,
          fileName: message.fileName ?? 'Video Clip',
          colors: c,
          onMinimizeToPip: () {
            Navigator.of(ctx).pop();
            _showInAppPipOverlay(
              context,
              url: url,
              title: message.fileName ?? 'Video Clip',
            );
          },
        ),
      );
      return;
    }

    // Document / file preview
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => _DocumentViewerDialog(
        url: url,
        fileName: message.fileName ?? 'Document',
        fileSize: message.fileSize ?? '',
        colors: c,
      ),
    );
  }

  void _showInAppPipOverlay(
    BuildContext context, {
    required String url,
    required String title,
  }) {
    final OverlayState? overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (BuildContext ctx) => _FloatingPipPlayer(
        url: url,
        title: title,
        onClose: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool isMe = message.isMe;
    final IconData typeIcon = switch (message.type) {
      MessageType.image => Icons.image_rounded,
      MessageType.video => Icons.videocam_rounded,
      _ => Icons.insert_drive_file_rounded,
    };

    return InkWell(
      onTap: () => _openPreview(context),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 290),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isMe ? c.outgoingBubble : c.incomingBubble,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (message.type == MessageType.image && message.fileUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  message.fileUrl!,
                  width: double.infinity,
                  height: 170,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    color: c.surfaceElevated,
                    child: Center(
                      child: Icon(
                        Icons.broken_image_rounded,
                        color: c.textMuted,
                      ),
                    ),
                  ),
                ),
              )
            else if (message.type == MessageType.video)
              Container(
                width: double.infinity,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.play_circle_fill_rounded,
                      color: Colors.white.withValues(alpha: 0.92),
                      size: 48,
                    ),
                    Positioned(
                      left: 10,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Play · PiP',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else if (message.mediaAsset != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  message.mediaAsset!,
                  width: double.infinity,
                  height: 148,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.accent.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    typeIcon,
                    color: isMe ? Colors.white : c.accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        message.fileName ?? message.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isMe ? Colors.white : c.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${message.fileSize ?? '1.2 MB'} · ${message.timestamp}',
                        style: TextStyle(
                          color: isMe
                              ? Colors.white.withValues(alpha: 0.72)
                              : c.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _download(context),
                  icon: Icon(
                    Icons.download_rounded,
                    size: 19,
                    color: isMe ? Colors.white : c.accent,
                  ),
                  tooltip: 'Download',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoPlayerDialog extends StatefulWidget {
  const _VideoPlayerDialog({
    required this.url,
    required this.fileName,
    required this.colors,
    required this.onMinimizeToPip,
  });

  final String url;
  final String fileName;
  final CalyxColors colors;
  final VoidCallback onMinimizeToPip;

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  late final String _viewId =
      'calyx-video-${DateTime.now().microsecondsSinceEpoch}';

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = widget.colors;
    return Dialog(
      backgroundColor: c.surface,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.videocam_rounded, color: c.accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () async {
                      final bool nativePip = await requestVideoPictureInPicture(
                        _viewId,
                      );
                      if (!nativePip && mounted) {
                        widget.onMinimizeToPip();
                      }
                    },
                    icon: Icon(
                      Icons.picture_in_picture_alt_rounded,
                      color: c.accent,
                    ),
                    tooltip: 'Picture-in-Picture',
                  ),
                  IconButton(
                    onPressed: () =>
                        downloadFileUrl(widget.url, fileName: widget.fileName),
                    icon: Icon(Icons.download_rounded, color: c.textPrimary),
                    tooltip: 'Download Video',
                  ),
                  IconButton(
                    onPressed: () => openUrlInNewTab(widget.url),
                    icon: Icon(Icons.open_in_new_rounded, color: c.textPrimary),
                    tooltip: 'Open in New Tab',
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: c.textSecondary),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: buildWebVideoPlayer(url: widget.url, viewId: _viewId),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingPipPlayer extends StatefulWidget {
  const _FloatingPipPlayer({
    required this.url,
    required this.title,
    required this.onClose,
  });

  final String url;
  final String title;
  final VoidCallback onClose;

  @override
  State<_FloatingPipPlayer> createState() => _FloatingPipPlayerState();
}

class _FloatingPipPlayerState extends State<_FloatingPipPlayer> {
  late final String _viewId =
      'calyx-pip-${DateTime.now().microsecondsSinceEpoch}';
  double _right = 20;
  double _bottom = 86;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: _right,
      bottom: _bottom,
      child: Material(
        elevation: 12,
        borderRadius: BorderRadius.circular(14),
        color: Colors.black,
        child: GestureDetector(
          onPanUpdate: (DragUpdateDetails details) {
            setState(() {
              _right = (_right - details.delta.dx).clamp(8.0, 800.0);
              _bottom = (_bottom - details.delta.dy).clamp(16.0, 800.0);
            });
          },
          child: SizedBox(
            width: 300,
            height: 200,
            child: Column(
              children: <Widget>[
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: const BoxDecoration(
                    color: Color(0xFF111B18),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.picture_in_picture_alt_rounded,
                        color: Colors.white70,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: widget.onClose,
                        child: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(14),
                    ),
                    child: buildWebVideoPlayer(
                      url: widget.url,
                      viewId: _viewId,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DocumentViewerDialog extends StatefulWidget {
  const _DocumentViewerDialog({
    required this.url,
    required this.fileName,
    required this.fileSize,
    required this.colors,
  });

  final String url;
  final String fileName;
  final String fileSize;
  final CalyxColors colors;

  @override
  State<_DocumentViewerDialog> createState() => _DocumentViewerDialogState();
}

class _DocumentViewerDialogState extends State<_DocumentViewerDialog> {
  late final String _viewId =
      'calyx-doc-${DateTime.now().microsecondsSinceEpoch}';
  String? _textContent;
  bool _loadingText = false;
  String? _textError;

  bool get _isTextFile {
    final String lower = widget.fileName.toLowerCase();
    return lower.endsWith('.txt') ||
        lower.endsWith('.md') ||
        lower.endsWith('.csv') ||
        lower.endsWith('.json') ||
        lower.endsWith('.log') ||
        lower.endsWith('.xml') ||
        lower.endsWith('.yaml') ||
        lower.endsWith('.yml') ||
        lower.endsWith('.dart') ||
        lower.endsWith('.js') ||
        lower.endsWith('.ts') ||
        lower.endsWith('.py') ||
        lower.endsWith('.html') ||
        lower.endsWith('.css');
  }

  bool get _isPdfOrInlineDoc {
    final String lower = widget.fileName.toLowerCase();
    return lower.endsWith('.pdf') || lower.endsWith('.svg');
  }

  @override
  void initState() {
    super.initState();
    if (_isTextFile) {
      _loadText();
    }
  }

  Future<void> _loadText() async {
    setState(() {
      _loadingText = true;
      _textError = null;
    });
    try {
      final http.Response res = await http
          .get(Uri.parse(widget.url))
          .timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (res.statusCode >= 200 && res.statusCode < 300) {
        setState(() {
          _textContent = res.body;
          _loadingText = false;
        });
      } else {
        setState(() {
          _textError = 'Could not load document (${res.statusCode}).';
          _loadingText = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _textError = 'Failed to load document preview.';
        _loadingText = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = widget.colors;
    return Dialog(
      backgroundColor: c.surface,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 600),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.description_rounded, color: c.accent, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        if (widget.fileSize.isNotEmpty)
                          Text(
                            widget.fileSize,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_textContent != null)
                    IconButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _textContent!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Document text copied')),
                        );
                      },
                      icon: Icon(Icons.copy_rounded, color: c.textPrimary),
                      tooltip: 'Copy Text',
                    ),
                  IconButton(
                    onPressed: () =>
                        downloadFileUrl(widget.url, fileName: widget.fileName),
                    icon: Icon(Icons.download_rounded, color: c.accent),
                    tooltip: 'Download Document',
                  ),
                  IconButton(
                    onPressed: () => openUrlInNewTab(widget.url),
                    icon: Icon(Icons.open_in_new_rounded, color: c.textPrimary),
                    tooltip: 'Open in New Tab',
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: c.textSecondary),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _isTextFile
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: _loadingText
                            ? const Center(child: CircularProgressIndicator())
                            : _textError != null
                            ? Center(
                                child: Text(
                                  _textError!,
                                  style: TextStyle(color: c.textSecondary),
                                ),
                              )
                            : SingleChildScrollView(
                                child: SelectableText(
                                  _textContent ?? '',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontFamily: 'monospace',
                                    fontSize: 13,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                      )
                    : (_isPdfOrInlineDoc && supportsBrowserMediaViews)
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: buildWebDocFrame(
                          url: widget.url,
                          viewId: _viewId,
                        ),
                      )
                    : Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.insert_drive_file_rounded,
                              size: 56,
                              color: c.accent,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              widget.fileName,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Preview is not available for this format in-app. Download or open it in a new tab.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: <Widget>[
                                ElevatedButton.icon(
                                  onPressed: () => downloadFileUrl(
                                    widget.url,
                                    fileName: widget.fileName,
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: c.accent,
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Download'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => openUrlInNewTab(widget.url),
                                  icon: const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Open in New Tab'),
                                ),
                              ],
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
}

class MobileChatDetailPage extends StatelessWidget {
  const MobileChatDetailPage({
    super.key,
    required this.store,
    required this.conversationId,
  });

  final CalyxStore store;
  final String conversationId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (BuildContext context, _) {
        final String activeId = store.selectedConversationId.isNotEmpty
            ? store.selectedConversationId
            : conversationId;
        final Conversation conv = store.conversations.firstWhere(
          (c) => c.id == activeId,
          orElse: () => store.selectedConversation,
        );
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ChatDetailView(
              store: store,
              conversation: conv,
              showBackButton: true,
            ),
          ),
        );
      },
    );
  }
}

class _OpenChatTabsStrip extends StatelessWidget {
  const _OpenChatTabsStrip({
    required this.store,
    required this.activeConversationId,
    this.onCloseLastMobileTab,
  });

  final CalyxStore store;
  final String activeConversationId;
  final VoidCallback? onCloseLastMobileTab;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final List<String> tabIds = <String>[...store.openChatTabIds];
    if (activeConversationId.isNotEmpty &&
        !tabIds.contains(activeConversationId)) {
      tabIds.add(activeConversationId);
    }
    final List<Conversation> tabs = tabIds
        .map(
          (String id) => store.conversations
              .where((Conversation conv) => conv.id == id)
              .firstOrNull,
        )
        .whereType<Conversation>()
        .toList();

    return Container(
      height: 44,
      width: double.infinity,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.cardBorder)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: <Widget>[
          ...tabs.map((Conversation conv) {
            final bool isActive = conv.id == activeConversationId;
            final String label = conv.contact.isGroup
                ? conv.contact.name
                : conv.contact.name.split(' ').first;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => store.selectConversation(conv.id),
                borderRadius: BorderRadius.circular(18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
                  decoration: BoxDecoration(
                    color: isActive ? c.accent : c.surfaceElevated,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isActive ? c.accent : c.cardBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isActive ? Colors.white : c.textPrimary,
                            fontSize: 12.5,
                            fontWeight: isActive
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      if (!isActive && conv.unreadCount > 0) ...<Widget>[
                        const SizedBox(width: 5),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: c.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () {
                          if (tabs.length <= 1 &&
                              onCloseLastMobileTab != null) {
                            store.closeChatTab(conv.id);
                            onCloseLastMobileTab!();
                            return;
                          }
                          store.closeChatTab(conv.id);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            Icons.close_rounded,
                            size: 13,
                            color: isActive
                                ? Colors.white.withValues(alpha: 0.9)
                                : c.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          InkWell(
            onTap: () => _showOpenTabPicker(context),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.accent.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.add_rounded, size: 15, color: c.accent),
                  const SizedBox(width: 2),
                  Text(
                    'Tab',
                    style: TextStyle(
                      color: c.accent,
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
    );
  }

  Future<void> _showOpenTabPicker(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final List<Conversation> all = store.conversations;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                child: Text(
                  'Open Chat Tab',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: all.length,
                  itemBuilder: (_, int i) {
                    final Conversation conv = all[i];
                    final bool alreadyOpen = store.openChatTabIds.contains(
                      conv.id,
                    );
                    return ListTile(
                      leading: CalyxAvatar(
                        contact: conv.contact,
                        radius: 19,
                        showOnlineDot: !conv.contact.isGroup,
                      ),
                      title: Text(
                        conv.contact.name,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        conv.lastMessagePreview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.textSecondary, fontSize: 12),
                      ),
                      trailing: alreadyOpen
                          ? Text(
                              'Open',
                              style: TextStyle(
                                color: c.accent,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : Icon(Icons.add_rounded, color: c.accent),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        store.selectConversation(conv.id);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChatThemeStudioPage extends StatefulWidget {
  const _ChatThemeStudioPage({
    required this.store,
    required this.conversationId,
  });

  final CalyxStore store;
  final String conversationId;

  @override
  State<_ChatThemeStudioPage> createState() => _ChatThemeStudioPageState();
}

class _ChatThemeStudioPageState extends State<_ChatThemeStudioPage> {
  String _subPage =
      'theme'; // 'theme' | 'bubble' | 'wallpaper' | 'solid_colors'
  bool _uploadingGallery = false;

  Conversation? get _conv => widget.store.conversations
      .where((c) => c.id == widget.conversationId)
      .firstOrNull;

  Future<void> _pickGalleryWallpaper() async {
    if (_uploadingGallery) return;
    setState(() => _uploadingGallery = true);
    try {
      Uint8List? bytes;
      String name = 'wallpaper.jpg';
      if (kIsWeb) {
        final ({String name, Uint8List bytes})? picked =
            await pickBrowserMediaFile(accept: 'image/*');
        if (picked != null) {
          bytes = picked.bytes;
          name = picked.name;
        }
      } else {
        final FilePickerResult? res = await FilePicker.platform.pickFiles(
          type: FileType.image,
          withData: true,
        );
        if (res != null && res.files.isNotEmpty) {
          bytes = res.files.first.bytes;
          name = res.files.first.name;
        }
      }
      if (bytes == null || bytes.isEmpty) return;
      final String ext = name.toLowerCase();
      final String mimeType = ext.endsWith('.png')
          ? 'image/png'
          : ext.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      final String? url = await widget.store.uploadLiveMedia(
        bytes: bytes,
        fileName: name,
        mimeType: mimeType,
      );
      if (!mounted) return;
      if (url != null && url.isNotEmpty) {
        widget.store.setConversationWallpaper(
          widget.conversationId,
          'url:$url',
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Custom gallery wallpaper applied')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not upload wallpaper image')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingGallery = false);
    }
  }

  void _handleBack() {
    if (_subPage == 'solid_colors') {
      setState(() => _subPage = 'wallpaper');
    } else if (_subPage == 'bubble' || _subPage == 'wallpaper') {
      setState(() => _subPage = 'theme');
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final Conversation? conv = _conv;
        final String currentWp = conv?.wallpaperId ?? 'default';
        final int currentBubble =
            conv?.themeColorValue ?? c.outgoingBubble.toARGB32();

        final String title = switch (_subPage) {
          'bubble' => 'Chat bubble',
          'wallpaper' => 'Wallpaper',
          'solid_colors' => 'Solid colours',
          _ => 'Chat theme',
        };

        return Scaffold(
          backgroundColor: c.canvas,
          appBar: AppBar(
            backgroundColor: c.surface,
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.arrow_back_rounded, color: c.textPrimary),
              onPressed: _handleBack,
            ),
            title: Text(
              title,
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            actions: <Widget>[
              if (_subPage == 'theme')
                TextButton(
                  onPressed: () {
                    widget.store.setConversationWallpaper(
                      widget.conversationId,
                      'default',
                    );
                    widget.store.setConversationTheme(
                      widget.conversationId,
                      0xFF0E7C5B,
                    );
                  },
                  child: Text(
                    'Reset',
                    style: TextStyle(
                      color: c.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          body: switch (_subPage) {
            'bubble' => _buildBubbleGrid(c, currentBubble),
            'wallpaper' => _buildWallpaperBrowser(c, currentWp),
            'solid_colors' => _buildSolidColorsGrid(c, currentWp),
            _ => _buildThemeBrowser(c, currentWp, currentBubble),
          },
        );
      },
    );
  }

  Widget _buildQuickActionCircle({
    required CalyxColors c,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? badgeColor,
    bool loading = false,
  }) {
    return Expanded(
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: loading
                        ? Padding(
                            padding: const EdgeInsets.all(13),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: c.accent,
                            ),
                          )
                        : Icon(icon, color: c.accent, size: 24),
                  ),
                  if (badgeColor != null)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: c.surface, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeBrowser(
    CalyxColors c,
    String currentWp,
    int currentBubble,
  ) {
    const List<String> categories = <String>[
      'Featured',
      'Nature',
      'Live',
      'Minimal',
      'Doodle',
      'Collaborations',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: <Widget>[
        Row(
          children: <Widget>[
            _buildQuickActionCircle(
              c: c,
              icon: Icons.chat_bubble_outline_rounded,
              label: 'Chat bubble',
              badgeColor: Color(currentBubble),
              onTap: () => setState(() => _subPage = 'bubble'),
            ),
            const SizedBox(width: 12),
            _buildQuickActionCircle(
              c: c,
              icon: Icons.wallpaper_rounded,
              label: 'Wallpaper',
              onTap: () => setState(() => _subPage = 'wallpaper'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Themes change your wallpaper and chat bubble colours.',
          style: TextStyle(color: c.textSecondary, fontSize: 12.5),
        ),
        const SizedBox(height: 18),
        ...categories.map((String cat) {
          final List<_ChatThemePreset> items = _chatThemePresets
              .where((p) => p.category == cat)
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                cat,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 162,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, int i) {
                    final _ChatThemePreset p = items[i];
                    final bool selected = currentWp == p.id;
                    return _buildPresetCard(
                      c: c,
                      preset: p,
                      selected: selected,
                      showMiniBubbles: true,
                      onTap: () {
                        widget.store.setConversationWallpaper(
                          widget.conversationId,
                          p.id,
                        );
                        widget.store.setConversationTheme(
                          widget.conversationId,
                          p.bubbleColor.toARGB32(),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildWallpaperBrowser(CalyxColors c, String currentWp) {
    const List<String> categories = <String>[
      'Featured',
      'Nature',
      'Live',
      'Minimal',
      'Doodle',
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: <Widget>[
        Row(
          children: <Widget>[
            _buildQuickActionCircle(
              c: c,
              icon: Icons.photo_library_outlined,
              label: 'Gallery',
              loading: _uploadingGallery,
              onTap: _pickGalleryWallpaper,
            ),
            const SizedBox(width: 12),
            _buildQuickActionCircle(
              c: c,
              icon: Icons.palette_outlined,
              label: 'Colour',
              onTap: () => setState(() => _subPage = 'solid_colors'),
            ),
          ],
        ),
        if (currentWp.startsWith('url:')) ...<Widget>[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.accent),
            ),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    currentWp.substring(4),
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        Icon(Icons.image_rounded, color: c.accent),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Custom Gallery Wallpaper Active',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                Icon(Icons.check_circle_rounded, color: c.accent),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        ...categories.map((String cat) {
          final List<_ChatThemePreset> items = _chatThemePresets
              .where((p) => p.category == cat)
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                cat,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 162,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, int i) {
                    final _ChatThemePreset p = items[i];
                    final bool selected = currentWp == p.id;
                    return _buildPresetCard(
                      c: c,
                      preset: p,
                      selected: selected,
                      showMiniBubbles: false,
                      onTap: () {
                        widget.store.setConversationWallpaper(
                          widget.conversationId,
                          p.id,
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildPresetCard({
    required CalyxColors c,
    required _ChatThemePreset preset,
    required bool selected,
    required bool showMiniBubbles,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 106,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? c.accent : c.cardBorder,
            width: selected ? 2.5 : 1,
          ),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: preset.gradientColors,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: <Widget>[
            if (preset.hasDoodle)
              Positioned.fill(
                child: CustomPaint(
                  painter: _DoodleWallpaperPainter(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              ),
            if (showMiniBubbles)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 22, 8, 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 58,
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: 64,
                        height: 18,
                        decoration: BoxDecoration(
                          color: preset.bubbleColor,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 48,
                        height: 15,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (preset.isLive)
              Positioned(
                top: 7,
                right: 7,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.motion_photos_on_rounded,
                        size: 11,
                        color: Colors.white,
                      ),
                      SizedBox(width: 2),
                      Text(
                        'Live',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (selected)
              Positioned(
                top: 7,
                left: 7,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: c.accent,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    size: 13,
                    color: Colors.white,
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                color: Colors.black.withValues(alpha: 0.42),
                child: Text(
                  preset.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBubbleGrid(CalyxColors c, int currentBubble) {
    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 18,
        crossAxisSpacing: 18,
      ),
      itemCount: _bubbleColorSwatches.length,
      itemBuilder: (_, int i) {
        final int col = _bubbleColorSwatches[i];
        final bool selected = currentBubble == col;
        return GestureDetector(
          onTap: () =>
              widget.store.setConversationTheme(widget.conversationId, col),
          child: Container(
            decoration: BoxDecoration(
              color: Color(col),
              shape: BoxShape.circle,
              border: selected
                  ? Border.all(color: Colors.white, width: 3)
                  : Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                      width: 1,
                    ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: Color(col).withValues(alpha: 0.55),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: selected
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 28)
                : null,
          ),
        );
      },
    );
  }

  Widget _buildSolidColorsGrid(CalyxColors c, String currentWp) {
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: _solidWallpaperSwatches.length,
      itemBuilder: (_, int i) {
        final int col = _solidWallpaperSwatches[i];
        final String wpKey = 'color:$col';
        final bool selected = currentWp == wpKey;
        return GestureDetector(
          onTap: () => widget.store.setConversationWallpaper(
            widget.conversationId,
            wpKey,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: Color(col),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? c.accent
                    : Colors.black.withValues(alpha: 0.1),
                width: selected ? 3 : 1,
              ),
            ),
            child: selected
                ? Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: c.accent,
                        child: const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        );
      },
    );
  }
}

class _ChatThemePreset {
  const _ChatThemePreset({
    required this.id,
    required this.category,
    required this.title,
    required this.gradientColors,
    required this.bubbleColor,
    this.isLive = false,
    this.hasDoodle = false,
  });

  final String id;
  final String category;
  final String title;
  final List<Color> gradientColors;
  final Color bubbleColor;
  final bool isLive;
  final bool hasDoodle;
}

const List<_ChatThemePreset> _chatThemePresets = <_ChatThemePreset>[
  // Featured
  _ChatThemePreset(
    id: 'default',
    category: 'Featured',
    title: 'Calyx Classic',
    gradientColors: <Color>[Color(0xFF0A1412), Color(0xFF102420)],
    bubbleColor: Color(0xFF0E7C5B),
  ),
  _ChatThemePreset(
    id: 'feat_obsidian',
    category: 'Featured',
    title: 'Obsidian Night',
    gradientColors: <Color>[Color(0xFF0A141E), Color(0xFF16283D)],
    bubbleColor: Color(0xFF1E6091),
  ),
  _ChatThemePreset(
    id: 'feat_sunset',
    category: 'Featured',
    title: 'Sunset Coral',
    gradientColors: <Color>[
      Color(0xFF2D142C),
      Color(0xFF510A32),
      Color(0xFF801336),
    ],
    bubbleColor: Color(0xFFE11D48),
  ),
  _ChatThemePreset(
    id: 'feat_royal',
    category: 'Featured',
    title: 'Royal Violet',
    gradientColors: <Color>[Color(0xFF1A1033), Color(0xFF3B1C6E)],
    bubbleColor: Color(0xFF7C3AED),
  ),
  _ChatThemePreset(
    id: 'mint',
    category: 'Featured',
    title: 'Emerald Mint',
    gradientColors: <Color>[Color(0xFF09231B), Color(0xFF134E4A)],
    bubbleColor: Color(0xFF10B981),
  ),

  // Nature
  _ChatThemePreset(
    id: 'nature_canyon',
    category: 'Nature',
    title: 'Red Canyon',
    gradientColors: <Color>[
      Color(0xFF431407),
      Color(0xFF9A3412),
      Color(0xFFC2410C),
    ],
    bubbleColor: Color(0xFFD97706),
  ),
  _ChatThemePreset(
    id: 'nature_forest',
    category: 'Nature',
    title: 'Pine Forest',
    gradientColors: <Color>[Color(0xFF052E16), Color(0xFF14532D)],
    bubbleColor: Color(0xFF16A34A),
  ),
  _ChatThemePreset(
    id: 'nature_ocean',
    category: 'Nature',
    title: 'Deep Ocean',
    gradientColors: <Color>[Color(0xFF082F49), Color(0xFF0369A1)],
    bubbleColor: Color(0xFF0EA5E9),
  ),
  _ChatThemePreset(
    id: 'nature_lavender',
    category: 'Nature',
    title: 'Lavender Mist',
    gradientColors: <Color>[Color(0xFF2E1065), Color(0xFF6D28D9)],
    bubbleColor: Color(0xFF8B5CF6),
  ),
  _ChatThemePreset(
    id: 'sand',
    category: 'Nature',
    title: 'Desert Sand',
    gradientColors: <Color>[Color(0xFFEDE2D0), Color(0xFFDCCAB0)],
    bubbleColor: Color(0xFFB45309),
  ),

  // Live
  _ChatThemePreset(
    id: 'live_aurora',
    category: 'Live',
    title: 'Aurora',
    gradientColors: <Color>[
      Color(0xFF042F2E),
      Color(0xFF0F766E),
      Color(0xFF10B981),
    ],
    bubbleColor: Color(0xFF059669),
    isLive: true,
  ),
  _ChatThemePreset(
    id: 'live_nebula',
    category: 'Live',
    title: 'Nebula',
    gradientColors: <Color>[
      Color(0xFF1E1B4B),
      Color(0xFF701A75),
      Color(0xFFBE185D),
    ],
    bubbleColor: Color(0xFFEC4899),
    isLive: true,
  ),
  _ChatThemePreset(
    id: 'live_biolum',
    category: 'Live',
    title: 'Bioluminescent',
    gradientColors: <Color>[
      Color(0xFF020617),
      Color(0xFF0F172A),
      Color(0xFF0284C7),
    ],
    bubbleColor: Color(0xFF0284C7),
    isLive: true,
  ),
  _ChatThemePreset(
    id: 'live_solar',
    category: 'Live',
    title: 'Solar Flare',
    gradientColors: <Color>[
      Color(0xFF450A0A),
      Color(0xFF991B1B),
      Color(0xFFF59E0B),
    ],
    bubbleColor: Color(0xFFEA580C),
    isLive: true,
  ),

  // Minimal
  _ChatThemePreset(
    id: 'midnight',
    category: 'Minimal',
    title: 'Midnight',
    gradientColors: <Color>[Color(0xFF0A141E), Color(0xFF0F1B29)],
    bubbleColor: Color(0xFF1E6091),
  ),
  _ChatThemePreset(
    id: 'min_slate',
    category: 'Minimal',
    title: 'Slate',
    gradientColors: <Color>[Color(0xFF0F172A), Color(0xFF1E293B)],
    bubbleColor: Color(0xFF334155),
  ),
  _ChatThemePreset(
    id: 'min_charcoal',
    category: 'Minimal',
    title: 'Charcoal',
    gradientColors: <Color>[Color(0xFF18181B), Color(0xFF27272A)],
    bubbleColor: Color(0xFF52525B),
  ),
  _ChatThemePreset(
    id: 'min_cream',
    category: 'Minimal',
    title: 'Warm Cream',
    gradientColors: <Color>[Color(0xFFFAF8F5), Color(0xFFEFE9DC)],
    bubbleColor: Color(0xFF0E7C5B),
  ),

  // Doodle
  _ChatThemePreset(
    id: 'doodle_classic',
    category: 'Doodle',
    title: 'Classic Doodle',
    gradientColors: <Color>[Color(0xFF0B141A), Color(0xFF111B21)],
    bubbleColor: Color(0xFF005C4B),
    hasDoodle: true,
  ),
  _ChatThemePreset(
    id: 'doodle_sky',
    category: 'Doodle',
    title: 'Sky Doodle',
    gradientColors: <Color>[Color(0xFF0C4A6E), Color(0xFF075985)],
    bubbleColor: Color(0xFF0284C7),
    hasDoodle: true,
  ),
  _ChatThemePreset(
    id: 'doodle_rose',
    category: 'Doodle',
    title: 'Rose Doodle',
    gradientColors: <Color>[Color(0xFF4C0519), Color(0xFF881337)],
    bubbleColor: Color(0xFFE11D48),
    hasDoodle: true,
  ),
  _ChatThemePreset(
    id: 'doodle_violet',
    category: 'Doodle',
    title: 'Violet Doodle',
    gradientColors: <Color>[Color(0xFF2E1065), Color(0xFF4C1D95)],
    bubbleColor: Color(0xFF7C3AED),
    hasDoodle: true,
  ),

  // Collaborations
  _ChatThemePreset(
    id: 'collab_calyx_gold',
    category: 'Collaborations',
    title: 'Calyx Gold',
    gradientColors: <Color>[
      Color(0xFF0A1412),
      Color(0xFF133A2E),
      Color(0xFF7C6218),
    ],
    bubbleColor: Color(0xFF0E7C5B),
  ),
  _ChatThemePreset(
    id: 'collab_cyber',
    category: 'Collaborations',
    title: 'Cyber Neon',
    gradientColors: <Color>[
      Color(0xFF090D16),
      Color(0xFF1E1B4B),
      Color(0xFF0E7490),
    ],
    bubbleColor: Color(0xFF06B6D4),
  ),
  _ChatThemePreset(
    id: 'collab_botanical',
    category: 'Collaborations',
    title: 'Botanical Art',
    gradientColors: <Color>[Color(0xFF14281D), Color(0xFF355834)],
    bubbleColor: Color(0xFF15803D),
  ),
  _ChatThemePreset(
    id: 'collab_terracotta',
    category: 'Collaborations',
    title: 'Terracotta',
    gradientColors: <Color>[Color(0xFF3E1F14), Color(0xFF7C3A22)],
    bubbleColor: Color(0xFFC2410C),
  ),
];

const List<int> _bubbleColorSwatches = <int>[
  0xFF0E7C5B,
  0xFF059669,
  0xFF10B981,
  0xFF16A34A,
  0xFF1E6091,
  0xFF0284C7,
  0xFF0EA5E9,
  0xFF06B6D4,
  0xFF2563EB,
  0xFF4F46E5,
  0xFF6B21A8,
  0xFF7C3AED,
  0xFF9333EA,
  0xFFC026D3,
  0xFFDB2777,
  0xFFE11D48,
  0xFFDC2626,
  0xFFEA580C,
  0xFFD97706,
  0xFFB45309,
  0xFFCA8A04,
  0xFF65A30D,
  0xFF0D9488,
  0xFF0F766E,
  0xFF334155,
  0xFF475569,
  0xFF52525B,
  0xFF71717A,
  0xFF831843,
  0xFF701A75,
  0xFF1E3A8A,
  0xFF064E3B,
];

const List<int> _solidWallpaperSwatches = <int>[
  0xFF9AD9E2,
  0xFF84CEC5,
  0xFF0FC78E,
  0xFFC2DFEC,
  0xFF00D6CE,
  0xFF00B8E6,
  0xFFCED8F5,
  0xFFC6D5DF,
  0xFFC9DFD0,
  0xFFD9DFBE,
  0xFFEBE4B8,
  0xFFEED3B0,
  0xFFEAB2B8,
  0xFFF27D7B,
  0xFFF64B77,
  0xFFCB2B65,
  0xFFF49567,
  0xFF7E7581,
  0xFF14A89D,
  0xFF00B5E2,
  0xFF0D71D6,
  0xFF5C8FA8,
  0xFF132D3B,
  0xFF382C5C,
];

_ChatThemePreset? _findThemePreset(String wpId) {
  for (final _ChatThemePreset p in _chatThemePresets) {
    if (p.id == wpId) return p;
  }
  return null;
}

BoxDecoration _buildWallpaperDecoration(
  String wpId,
  CalyxColors c,
  bool isDark,
) {
  if (wpId.startsWith('url:')) {
    final String url = wpId.substring(4);
    if (url.isNotEmpty) {
      return BoxDecoration(
        color: c.canvas,
        image: DecorationImage(
          image: NetworkImage(url),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
            BlendMode.darken,
          ),
        ),
      );
    }
  }
  if (wpId.startsWith('color:')) {
    final int? val = int.tryParse(wpId.substring(6));
    if (val != null) {
      return BoxDecoration(color: Color(val));
    }
  }
  if (wpId == 'default' || wpId.isEmpty) {
    return BoxDecoration(color: c.canvas);
  }
  final _ChatThemePreset? preset = _findThemePreset(wpId);
  if (preset != null) {
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: preset.gradientColors,
      ),
    );
  }
  return BoxDecoration(color: c.canvas);
}

class _DoodleWallpaperPainter extends CustomPainter {
  const _DoodleWallpaperPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    const double step = 56;
    int idx = 0;
    for (double y = 18; y < size.height; y += step) {
      for (double x = 18; x < size.width; x += step) {
        final int kind = idx % 4;
        if (kind == 0) {
          canvas.drawCircle(Offset(x, y), 8, p);
        } else if (kind == 1) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(x, y), width: 16, height: 12),
              const Radius.circular(4),
            ),
            p,
          );
        } else if (kind == 2) {
          final Path tri = Path()
            ..moveTo(x, y - 8)
            ..lineTo(x + 8, y + 7)
            ..lineTo(x - 8, y + 7)
            ..close();
          canvas.drawPath(tri, p);
        } else {
          canvas.drawLine(Offset(x - 7, y - 7), Offset(x + 7, y + 7), p);
          canvas.drawLine(Offset(x + 7, y - 7), Offset(x - 7, y + 7), p);
        }
        idx++;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DoodleWallpaperPainter oldDelegate) =>
      oldDelegate.color != color;
}

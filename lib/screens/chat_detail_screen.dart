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
  final ScrollController _scrollController = ScrollController();
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _typingTimer;
  Timer? _recordTimer;
  bool _sentTypingTrue = false;
  bool _isRecording = false;
  int _recordSeconds = 0;

  @override
  void dispose() {
    _typingTimer?.cancel();
    _recordTimer?.cancel();
    if (_sentTypingTrue) {
      widget.store.sendTyping(widget.conversation.id, false);
    }
    _recorder.dispose();
    _composer.dispose();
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
    widget.store.sendTextMessage(widget.conversation.id, text);
    _composer.clear();
    _scrollToBottom();
  }

  Future<void> _pickAndSendAttachment() async {
    if (!widget.store.isAuthenticated ||
        !widget.conversation.id.startsWith('dm_')) {
      widget.store.sendSampleAttachment(widget.conversation.id);
      _scrollToBottom();
      return;
    }

    final CalyxColors c = context.calyx;
    final FileType? chosen = await showModalBottomSheet<FileType>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  leading: Icon(Icons.photo_library_rounded, color: c.accent),
                  title: Text(
                    'Photo or Video Clip',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'JPG, PNG, GIF, MP4, MOV, WebM',
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                  onTap: () => Navigator.of(ctx).pop(FileType.media),
                ),
                ListTile(
                  leading: Icon(Icons.description_rounded, color: c.accent),
                  title: Text(
                    'Document / File',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'PDF, DOCX, ZIP, TXT, or any file',
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                  onTap: () => Navigator.of(ctx).pop(FileType.any),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen == null) return;

    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: chosen,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final PlatformFile file = result.files.first;
    final Uint8List? bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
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
          content: Text('Sending ${file.name}...'),
          duration: const Duration(seconds: 1),
        ),
      );
    }

    try {
      await widget.store.sendFileAttachment(
        widget.conversation.id,
        fileName: file.name,
        bytes: bytes,
      );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to send file: $e')));
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      }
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
    final Contact contact = widget.conversation.contact;
    final List<ChatMessage> messages = widget.conversation.messages;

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
                onSelected: (String value) async {
                  if (value == 'clear') {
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
                      await widget.store.clearConversationMessages(
                        widget.conversation.id,
                      );
                    }
                  } else if (value == 'close') {
                    widget.store.closeActiveConversation();
                    if (widget.showBackButton && context.mounted) {
                      Navigator.of(context).maybePop();
                    }
                  }
                },
                itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'clear',
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.delete_sweep_outlined,
                          size: 18,
                          color: c.textPrimary,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Clear Messages',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.showBackButton)
                    PopupMenuItem<String>(
                      value: 'close',
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: c.textPrimary,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Close Chat Window',
                            style: TextStyle(color: c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                ],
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
                    'End-to-End Encrypted · Disappearing: ${widget.store.security.disappearingMessages}',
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
        // Messages stream
        Expanded(
          child: Container(
            color: c.canvas,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              itemCount: messages.length + 1,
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
                        'Today',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }

                final ChatMessage msg = messages[index - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MessageRow(message: msg),
                );
              },
            ),
          ),
        ),
        // Bottom message composer bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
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
                        onPressed: _startRecording,
                        icon: Icon(Icons.mic_none_rounded, color: c.accent),
                        tooltip: 'Record voice note',
                      ),
                      IconButton(
                        onPressed: _pickAndSendAttachment,
                        icon: Icon(
                          Icons.attach_file_rounded,
                          color: c.textSecondary,
                        ),
                        tooltip: 'Send photo, video, or document',
                      ),
                      Expanded(
                        child: TextField(
                          controller: _composer,
                          textInputAction: TextInputAction.send,
                          onChanged: _onComposerChanged,
                          onSubmitted: (_) => _send(),
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14.5,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                'Type message to ${contact.name.split(' ').first}...',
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
                      const SizedBox(width: 8),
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
}

class _MessageRow extends StatelessWidget {
  const _MessageRow({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool isMe = message.isMe;

    Widget bubble;
    switch (message.type) {
      case MessageType.voiceNote:
        bubble = VoiceNoteBubble(message: message);
      case MessageType.file:
      case MessageType.image:
      case MessageType.video:
        bubble = _MediaAttachmentBubble(message: message);
      case MessageType.text:
        bubble = Container(
          constraints: const BoxConstraints(maxWidth: 380),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isMe ? c.outgoingBubble : c.incomingBubble,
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

    return Row(
      mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        if (!isMe) ...<Widget>[
          ClipOval(
            child: Image.asset(
              message.senderAvatar,
              width: 28,
              height: 28,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(child: bubble),
      ],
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
        final Conversation conv = store.conversations.firstWhere(
          (c) => c.id == conversationId,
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

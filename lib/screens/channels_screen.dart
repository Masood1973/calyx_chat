import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'call_screen.dart';
import 'voice_lounge_screen.dart';

class ChannelsScreen extends StatefulWidget {
  const ChannelsScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<ChannelsScreen> createState() => _ChannelsScreenState();
}

class _ChannelsScreenState extends State<ChannelsScreen> {
  String _query = '';
  String? _openChannelId;
  final TextEditingController _channelMsgController = TextEditingController();

  @override
  void dispose() {
    _channelMsgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final List<CommunityChannel> channels = widget.store.filteredChannels(
      _query,
    );
    final VoiceLounge lounge = widget.store.voiceLounge;

    if (_openChannelId != null && widget.store.channels.isNotEmpty) {
      final CommunityChannel active = widget.store.channels.firstWhere(
        (CommunityChannel ch) => ch.id == _openChannelId,
        orElse: () => widget.store.channels.first,
      );
      return _buildChannelThread(context, active);
    }

    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Row(
            children: <Widget>[
              const CalyxBrandLogo(iconSize: 30, showWordmark: false),
              const SizedBox(width: 10),
              Text(
                'Channels',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => _showCreateChannelDialog(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.accent.withValues(alpha: 0.3)),
                  ),
                  child: Icon(Icons.edit_outlined, color: c.accent, size: 18),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: () => widget.store.setSection(AppSection.profile),
                borderRadius: BorderRadius.circular(18),
                child: CalyxCircleImage(
                  path: widget.store.currentUserAvatarUrl,
                  size: 32,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: TextField(
            onChanged: (String v) => setState(() => _query = v),
            style: TextStyle(color: c.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Community search',
              prefixIcon: Icon(
                Icons.search_rounded,
                color: c.textMuted,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: <Widget>[
              // Communities & Spaces header
              Row(
                children: <Widget>[
                  const CalyxBrandLogo(iconSize: 28, showWordmark: false),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'COMMUNITIES & SPACES',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      Text(
                        'CalyxChat',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // First two channels (# general-lounge, # botany-tech-discussion)
              ...channels
                  .take(2)
                  .map(
                    (CommunityChannel ch) => _ChannelTile(
                      channel: ch,
                      onTap: () => setState(() => _openChannelId = ch.id),
                    ),
                  ),
              // Live Voice Lounge card
              _LiveVoiceLoungeCard(
                lounge: lounge,
                isMuted: widget.store.isLoungeMuted,
                isSpeakerOn: widget.store.isLoungeSpeakerOn,
                onToggleJoin: () => openVoiceLoungeScreen(context, widget.store),
                onToggleMute: widget.store.toggleLoungeMute,
                onToggleSpeaker: widget.store.toggleLoungeSpeaker,
                onRename: widget.store.isAuthenticated
                    ? () => _showRenameLoungeDialog(context, lounge.title)
                    : null,
                onOpenGroupCall: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CallScreen(
                        contact:
                            widget.store.contacts.firstOrNull ??
                            widget.store.selectedConversation.contact,
                        initialMode: CallMode.groupVideo,
                      ),
                    ),
                  );
                },
              ),
              // Remaining channels (# announcements, # plant-care-community)
              ...channels
                  .skip(2)
                  .map(
                    (CommunityChannel ch) => _ChannelTile(
                      channel: ch,
                      onTap: () => setState(() => _openChannelId = ch.id),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChannelThread(BuildContext context, CommunityChannel ch) {
    final CalyxColors c = context.calyx;
    return Column(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(bottom: BorderSide(color: c.cardBorder)),
          ),
          child: Row(
            children: <Widget>[
              IconButton(
                onPressed: () => setState(() => _openChannelId = null),
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  color: c.textPrimary,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '# ${ch.slug}',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${ch.subtitle} · ${ch.memberCountLabel} members',
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _showRenameChannelDialog(context, ch),
                icon: Icon(Icons.edit_outlined, size: 19, color: c.accent),
                tooltip: 'Rename Channel',
              ),
              const EncryptedBanner(text: 'Encrypted Space'),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: ch.messages.length,
            itemBuilder: (BuildContext context, int i) {
              final ChatMessage m = ch.messages[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ClipOval(
                      child: Image.asset(
                        m.senderAvatar,
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  m.senderName,
                                  style: TextStyle(
                                    color: c.accent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  m.timestamp,
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              m.text,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 14,
                                height: 1.38,
                              ),
                            ),
                            if (m.mediaAsset != null) ...<Widget>[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.asset(
                                  m.mediaAsset!,
                                  height: 150,
                                  width: 240,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _channelMsgController,
                  onSubmitted: (String v) {
                    widget.store.postChannelMessage(ch.id, v);
                    _channelMsgController.clear();
                  },
                  decoration: InputDecoration(
                    hintText: 'Message #${ch.slug}...',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () {
                  widget.store.postChannelMessage(
                    ch.id,
                    _channelMsgController.text,
                  );
                  _channelMsgController.clear();
                },
                style: IconButton.styleFrom(backgroundColor: c.accent),
                icon: const Icon(
                  Icons.send_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showCreateChannelDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final TextEditingController slugCtrl = TextEditingController();
    final TextEditingController subtitleCtrl = TextEditingController();
    String? errorMsg;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocalState) {
            return AlertDialog(
              backgroundColor: c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: <Widget>[
                  Icon(Icons.tag_rounded, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Create Channel',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: slugCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'Channel name (e.g. product-launch)',
                        prefixText: '# ',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subtitleCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        hintText:
                            'Topic / description (e.g. Design & releases)',
                      ),
                    ),
                    if (errorMsg != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: c.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final String slug = slugCtrl.text.trim();
                          if (slug.length < 2) {
                            setLocalState(() {
                              errorMsg = 'Enter at least 2 characters';
                            });
                            return;
                          }
                          setLocalState(() {
                            saving = true;
                            errorMsg = null;
                          });
                          try {
                            final CommunityChannel? created = await widget.store
                                .createChannel(
                                  slug: slug,
                                  subtitle: subtitleCtrl.text.trim(),
                                );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                            }
                            if (created != null && mounted) {
                              setState(() => _openChannelId = created.id);
                            }
                          } catch (e) {
                            setLocalState(() {
                              saving = false;
                              errorMsg = e.toString().replaceFirst(
                                'Exception: ',
                                '',
                              );
                            });
                          }
                        },
                  child: Text(saving ? 'Creating...' : 'Create'),
                ),
              ],
            );
          },
        );
      },
    );

    slugCtrl.dispose();
    subtitleCtrl.dispose();
  }

  Future<void> _showRenameChannelDialog(
    BuildContext context,
    CommunityChannel ch,
  ) async {
    final CalyxColors c = context.calyx;
    final TextEditingController slugCtrl = TextEditingController(text: ch.slug);
    final TextEditingController subtitleCtrl = TextEditingController(
      text: ch.subtitle,
    );
    String? errorMsg;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocalState) {
            return AlertDialog(
              backgroundColor: c.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: <Widget>[
                  Icon(Icons.edit_rounded, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    'Rename Channel',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      controller: slugCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'Channel name',
                        prefixText: '# ',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: subtitleCtrl,
                      style: TextStyle(color: c.textPrimary, fontSize: 14),
                      decoration: const InputDecoration(
                        hintText: 'Topic / description',
                      ),
                    ),
                    if (errorMsg != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          color: Color(0xFFEF4444),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: c.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final String slug = slugCtrl.text.trim();
                          if (slug.length < 2) {
                            setLocalState(() {
                              errorMsg = 'Enter at least 2 characters';
                            });
                            return;
                          }
                          setLocalState(() {
                            saving = true;
                            errorMsg = null;
                          });
                          try {
                            await widget.store.renameChannel(
                              channelId: ch.id,
                              slug: slug,
                              subtitle: subtitleCtrl.text.trim(),
                            );
                            if (ctx.mounted) {
                              Navigator.of(ctx).pop();
                            }
                          } catch (e) {
                            setLocalState(() {
                              saving = false;
                              errorMsg = e.toString().replaceFirst(
                                'Exception: ',
                                '',
                              );
                            });
                          }
                        },
                  child: Text(saving ? 'Saving...' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );

    slugCtrl.dispose();
    subtitleCtrl.dispose();
  }

  Future<void> _showRenameLoungeDialog(
    BuildContext context,
    String currentTitle,
  ) async {
    final CalyxColors c = context.calyx;
    final TextEditingController ctrl = TextEditingController(
      text: currentTitle,
    );
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Rename Voice Lounge',
            style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: TextStyle(color: c.textPrimary),
            decoration: const InputDecoration(
              labelText: 'Lounge Name',
              hintText: 'Live Voice Lounge',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final String title = ctrl.text.trim();
                if (title.isEmpty) return;
                Navigator.of(ctx).pop();
                await widget.store.renameVoiceLounge(title);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    ctrl.dispose();
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({required this.channel, required this.onTap});

  final CommunityChannel channel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '#',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            channel.slug,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (channel.isAnnouncement) ...<Widget>[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.campaign_rounded,
                            size: 16,
                            color: c.textSecondary,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      channel.subtitle,
                      style: TextStyle(color: c.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${channel.lastSender}: ${channel.lastMessage}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.people_alt_rounded,
                        size: 13,
                        color: c.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        channel.memberCountLabel,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (channel.hasUnread) ...<Widget>[
                    const SizedBox(height: 16),
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveVoiceLoungeCard extends StatelessWidget {
  const _LiveVoiceLoungeCard({
    required this.lounge,
    required this.isMuted,
    required this.isSpeakerOn,
    required this.onToggleJoin,
    required this.onToggleMute,
    required this.onToggleSpeaker,
    required this.onOpenGroupCall,
    this.onRename,
  });

  final VoiceLounge lounge;
  final bool isMuted;
  final bool isSpeakerOn;
  final VoidCallback onToggleJoin;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onOpenGroupCall;
  final VoidCallback? onRename;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: dark
              ? const <Color>[Color(0xFF143127), Color(0xFF10241E)]
              : const <Color>[Color(0xFFE4F6EC), Color(0xFFF0FAF5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: c.accent.withValues(alpha: 0.42)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.mic_rounded, color: c.accent, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  lounge.title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onRename != null)
                InkWell(
                  onTap: onRename,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              InkWell(
                onTap: onOpenGroupCall,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.videocam_outlined,
                    size: 18,
                    color: c.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (lounge.speakers.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'No one in the lounge yet. Tap "+ Join Room" to start.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.textSecondary, fontSize: 12.5),
              ),
            )
          else
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: lounge.speakers.map((Contact sp) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    CalyxAvatar(contact: sp, radius: 22, showRing: true),
                    const SizedBox(height: 6),
                    Text(
                      sp.name.split(' ').first,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              InkWell(
                onTap: onToggleJoin,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: lounge.isJoined ? c.surface : c.accent,
                    borderRadius: BorderRadius.circular(20),
                    border: lounge.isJoined
                        ? Border.all(color: c.accent)
                        : null,
                  ),
                  child: Text(
                    lounge.isJoined ? '✓ Leave Room' : '+ Join Room',
                    style: TextStyle(
                      color: lounge.isJoined ? c.accent : Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (lounge.isJoined) ...<Widget>[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onToggleMute,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isMuted
                          ? c.danger.withValues(alpha: 0.16)
                          : c.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isMuted
                            ? c.danger.withValues(alpha: 0.5)
                            : c.cardBorder,
                      ),
                    ),
                    child: Icon(
                      isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                      size: 16,
                      color: isMuted ? c.danger : c.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: onToggleSpeaker,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isSpeakerOn ? c.accentSoft : c.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSpeakerOn
                            ? c.accent.withValues(alpha: 0.45)
                            : c.cardBorder,
                      ),
                    ),
                    child: Icon(
                      isSpeakerOn
                          ? Icons.volume_up_rounded
                          : Icons.hearing_rounded,
                      size: 16,
                      color: isSpeakerOn ? c.accent : c.textSecondary,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Icon(Icons.headphones_rounded, size: 14, color: c.textSecondary),
              const SizedBox(width: 5),
              Text(
                '${lounge.listenerCount} in lounge',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

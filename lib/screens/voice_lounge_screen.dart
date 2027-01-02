import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart' show CalyxAvatar;

void openVoiceLoungeScreen(BuildContext context, CalyxStore store) {
  store.setLoungeMinimized(false);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => VoiceLoungeScreen(store: store),
    ),
  );
}

class VoiceLoungeMiniBar extends StatelessWidget {
  const VoiceLoungeMiniBar({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final VoiceLounge lounge = store.voiceLounge;
    if (!lounge.isJoined || !store.isLoungeMinimized) {
      return const SizedBox.shrink();
    }
    final CalyxColors c = context.calyx;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => openVoiceLoungeScreen(context, store),
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 6, 12, 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[c.accent, c.accentGlow],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: c.accent.withValues(alpha: 0.35),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.podcasts_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${lounge.title} · ${lounge.listenerCount} online',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
              IconButton(
                onPressed: store.toggleLoungeMute,
                icon: Icon(
                  store.isLoungeMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              IconButton(
                onPressed: store.toggleVoiceLoungeJoin,
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.only(left: 4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VoiceLoungeScreen extends StatefulWidget {
  const VoiceLoungeScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<VoiceLoungeScreen> createState() => _VoiceLoungeScreenState();
}

class _VoiceLoungeScreenState extends State<VoiceLoungeScreen> {
  final TextEditingController _chatCtrl = TextEditingController();
  final ScrollController _chatScroll = ScrollController();
  Timer? _clockTimer;
  DateTime _lastChatSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  String _giftBanner = '';
  String _reactionBurst = '';
  bool _pinUnlocked = false;

  @override
  void initState() {
    super.initState();
    if (!widget.store.voiceLounge.isJoined) {
      widget.store.toggleVoiceLoungeJoin();
    }
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _chatCtrl.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  List<Color> _themeGradient(String themeId) {
    switch (themeId) {
      case 'royal_gold':
        return const <Color>[Color(0xFF2B1D08), Color(0xFF140D04)];
      case 'neon_party':
        return const <Color>[Color(0xFF240B36), Color(0xFF0E0B22)];
      case 'sunset':
        return const <Color>[Color(0xFF3B151B), Color(0xFF160B18)];
      case 'eid_night':
        return const <Color>[Color(0xFF0D283A), Color(0xFF06131D)];
      default:
        return const <Color>[Color(0xFF0A2E25), Color(0xFF071612)];
    }
  }

  bool get _isHostOrAdmin {
    final String myId = widget.store.currentUser?.id ?? '';
    final VoiceLounge l = widget.store.voiceLounge;
    return l.hostId.isEmpty || l.hostId == myId || l.adminIds.contains(myId);
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _triggerReaction(String emoji) {
    setState(() => _reactionBurst = emoji);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted && _reactionBurst == emoji) {
        setState(() => _reactionBurst = '');
      }
    });
  }

  void _triggerGiftBanner(String text) {
    setState(() => _giftBanner = text);
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted && _giftBanner == text) {
        setState(() => _giftBanner = '');
      }
    });
  }

  Future<void> _sendChat() async {
    final String text = _chatCtrl.text.trim();
    if (text.isEmpty) return;
    final VoiceLounge l = widget.store.voiceLounge;
    if (l.slowModeSeconds > 0 && !_isHostOrAdmin) {
      final int elapsed = DateTime.now().difference(_lastChatSentAt).inSeconds;
      if (elapsed < l.slowModeSeconds) {
        _showToast('Slow Mode: wait ${l.slowModeSeconds - elapsed}s');
        return;
      }
    }
    _lastChatSentAt = DateTime.now();
    _chatCtrl.clear();
    final String myId = widget.store.currentUser?.id ?? '';
    final String fanBadge =
        l.fanClubMembers.contains(myId) ? 'FAN' : '';
    await widget.store.performVoiceLoungeAction(<String, dynamic>{
      'action': 'send_chat',
      'text': text,
      'wealthLevel': widget.store.loungeWealthLevel,
      'svipLevel': widget.store.loungeSvipLevel,
      'fanBadge': fanBadge,
    });
    if (_chatScroll.hasClients) {
      _chatScroll.animateTo(
        _chatScroll.position.maxScrollExtent + 60,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _showRenameDialog() async {
    final TextEditingController ctrl =
        TextEditingController(text: widget.store.voiceLounge.title);
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Rename Voice Lounge'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Room Title'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final String t = ctrl.text.trim();
              Navigator.of(ctx).pop();
              if (t.isNotEmpty) await widget.store.renameVoiceLounge(t);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  Future<void> _showNoticeDialog() async {
    final TextEditingController ctrl =
        TextEditingController(text: widget.store.voiceLounge.notice);
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Room Notice & Rules'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Pinned Announcement'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final String n = ctrl.text.trim();
              Navigator.of(ctx).pop();
              await widget.store.performVoiceLoungeAction(<String, dynamic>{
                'action': 'set_notice',
                'notice': n,
              });
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  void _showAudienceSheet() {
    final CalyxColors c = context.calyx;
    String query = '';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          final VoiceLounge l = widget.store.voiceLounge;
          final List<Contact> list = l.speakers
              .where((Contact u) =>
                  query.trim().isEmpty ||
                  u.name.toLowerCase().contains(query.toLowerCase()))
              .toList();
          final List<VoiceLoungeSeat> rankedSeats = l.seats
              .where((VoiceLoungeSeat s) => s.user != null && s.diamondsReceived > 0)
              .toList()
            ..sort((VoiceLoungeSeat a, VoiceLoungeSeat b) =>
                b.diamondsReceived.compareTo(a.diamondsReceived));

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.65,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Online Audience (${l.listenerCount}) & Top Gifters',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      onChanged: (String v) => setLocal(() => query = v),
                      decoration: const InputDecoration(
                        hintText: 'Search members...',
                        prefixIcon: Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                    ),
                    if (rankedSeats.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        'Top Star Seats',
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: rankedSeats.take(3).map((VoiceLoungeSeat s) {
                          return Chip(
                            label: Text('${s.user!.name}: 💎 ${s.diamondsReceived}'),
                          );
                        }).toList(),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Expanded(
                      child: list.isEmpty
                          ? Center(
                              child: Text(
                                'No matching members online.',
                                style: TextStyle(color: c.textSecondary),
                              ),
                            )
                          : ListView.builder(
                              itemCount: list.length,
                              itemBuilder: (BuildContext _, int i) {
                                final Contact u = list[i];
                                final bool isAdmin = l.adminIds.contains(u.id);
                                return ListTile(
                                  leading: CalyxAvatar(
                                    contact: u,
                                    radius: 20,
                                    showOnlineDot: true,
                                  ),
                                  title: Text(u.name),
                                  subtitle: Text(
                                    isAdmin
                                        ? 'Room Admin · ${u.handle}'
                                        : u.handle,
                                  ),
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    _showProfilePopup(u);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showProfilePopup(Contact user, {VoiceLoungeSeat? seat}) {
    final CalyxColors c = context.calyx;
    final VoiceLounge l = widget.store.voiceLounge;
    final String myId = widget.store.currentUser?.id ?? '';
    final bool isMe = user.id == myId;
    final bool isAdmin = l.adminIds.contains(user.id);
    final bool isFollowing = widget.store.loungeFollowedIds.contains(user.id);
    final String? cpId = l.cpPairs[user.id];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CalyxAvatar(contact: user, radius: 34, showOnlineDot: true),
              const SizedBox(height: 8),
              Text(
                user.name,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${user.handle} · Wealth Lv.${widget.store.loungeWealthLevel} · SVIP ${widget.store.loungeSvipLevel}',
                style: TextStyle(color: c.textSecondary, fontSize: 12),
              ),
              if (cpId != null) ...<Widget>[
                const SizedBox(height: 4),
                const Chip(label: Text('💞 CP / Bestie Linked')),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  if (!isMe)
                    FilledButton.icon(
                      onPressed: () {
                        widget.store.toggleFollowLoungeUser(user.id);
                        Navigator.of(ctx).pop();
                      },
                      icon: Icon(
                        isFollowing ? Icons.check_rounded : Icons.person_add_rounded,
                        size: 16,
                      ),
                      label: Text(isFollowing ? 'Following' : 'Follow'),
                    ),
                  if (!isMe)
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _showQuickDmDialog(user);
                      },
                      icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
                      label: const Text('Message'),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _showGiftSheet(initialSeatIndex: seat?.index ?? 0);
                    },
                    icon: const Icon(Icons.card_giftcard_rounded, size: 16),
                    label: const Text('Send Gift'),
                  ),
                  if (!isMe)
                    OutlinedButton.icon(
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await widget.store.performVoiceLoungeAction(<String, dynamic>{
                          'action': 'pair_cp',
                          'targetUserId': user.id,
                        });
                        _showToast('CP / Bestie badge paired with ${user.name}!');
                      },
                      icon: const Icon(Icons.favorite_rounded, size: 16),
                      label: const Text('Pair CP'),
                    ),
                ],
              ),
              if (_isHostOrAdmin && !isMe) ...<Widget>[
                const Divider(height: 22),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: <Widget>[
                    if (seat != null)
                      ActionChip(
                        label: Text(seat.isMuted ? 'Unmute Mic' : 'Mute Mic'),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await widget.store.performVoiceLoungeAction(<String, dynamic>{
                            'action': 'toggle_seat_mute',
                            'seatIndex': seat.index,
                          });
                        },
                      ),
                    if (seat != null)
                      ActionChip(
                        label: const Text('60s Timer'),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await widget.store.performVoiceLoungeAction(<String, dynamic>{
                            'action': 'set_seat_timer',
                            'seatIndex': seat.index,
                            'seconds': 60,
                          });
                        },
                      ),
                    if (seat != null)
                      ActionChip(
                        label: const Text('Kick from Seat'),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await widget.store.performVoiceLoungeAction(<String, dynamic>{
                            'action': 'leave_seat',
                            'seatIndex': seat.index,
                          });
                        },
                      ),
                    ActionChip(
                      label: Text(isAdmin ? 'Remove Admin' : 'Make Admin'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await widget.store.performVoiceLoungeAction(<String, dynamic>{
                          'action': 'toggle_admin',
                          'userId': user.id,
                        });
                      },
                    ),
                    ActionChip(
                      label: const Text('Kick Room'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await widget.store.performVoiceLoungeAction(<String, dynamic>{
                          'action': 'kick_user',
                          'userId': user.id,
                        });
                      },
                    ),
                    ActionChip(
                      label: const Text('Ban'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await widget.store.performVoiceLoungeAction(<String, dynamic>{
                          'action': 'ban_user',
                          'userId': user.id,
                        });
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQuickDmDialog(Contact user) async {
    final TextEditingController ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('DM ${user.name}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'Write a private message...'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final String msg = ctrl.text.trim();
              Navigator.of(ctx).pop();
              if (msg.isEmpty) return;
              await widget.store.selectContactById(user.id);
              final String cid = widget.store.selectedConversationId;
              if (cid.isNotEmpty) {
                widget.store.sendTextMessage(cid, msg);
              }
              _showToast('Private message sent to ${user.name}');
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  void _showGiftSheet({int initialSeatIndex = 0}) {
    final CalyxColors c = context.calyx;
    int selectedSeat = initialSeatIndex;
    int combo = 1;
    final List<Map<String, dynamic>> gifts = <Map<String, dynamic>>[
      <String, dynamic>{'name': 'Rose', 'emoji': '🌹', 'cost': 5},
      <String, dynamic>{'name': 'Chai', 'emoji': '☕', 'cost': 10},
      <String, dynamic>{'name': 'Heart', 'emoji': '💖', 'cost': 25},
      <String, dynamic>{'name': 'Crown', 'emoji': '👑', 'cost': 50},
      <String, dynamic>{'name': 'Sports Car', 'emoji': '🏎️', 'cost': 150},
      <String, dynamic>{'name': 'Rocket', 'emoji': '🚀', 'cost': 300},
      <String, dynamic>{'name': 'Royal Palace', 'emoji': '🏰', 'cost': 500},
      <String, dynamic>{'name': 'Golden Dragon', 'emoji': '🐉', 'cost': 1000},
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          final VoiceLounge l = widget.store.voiceLounge;
          final List<VoiceLoungeSeat> occupied = l.seats
              .take(l.seatCount)
              .where((VoiceLoungeSeat s) => s.user != null)
              .toList();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        '💎 ${widget.store.loungeDiamonds} Diamonds · Lv.${widget.store.loungeWealthLevel}',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          widget.store.addFreeTestDiamonds(500);
                          setLocal(() {});
                          _showToast('+500 Free Test Diamonds added!');
                        },
                        child: const Text('+500 Free (Test)'),
                      ),
                    ],
                  ),
                  if (occupied.isNotEmpty) ...<Widget>[
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: occupied.map((VoiceLoungeSeat s) {
                          final bool sel = s.index == selectedSeat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(s.user!.name),
                              selected: sel,
                              onSelected: (_) => setLocal(() => selectedSeat = s.index),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: <int>[1, 10, 66, 520].map((int m) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('x$m'),
                          selected: combo == m,
                          onSelected: (_) => setLocal(() => combo = m),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: gifts.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.9,
                    ),
                    itemBuilder: (BuildContext _, int i) {
                      final Map<String, dynamic> g = gifts[i];
                      final int totalCost = (g['cost'] as int) * combo;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () async {
                          if (widget.store.loungeDiamonds < totalCost) {
                            _showToast('Not enough Diamonds! Tap "+500 Free (Test)".');
                            return;
                          }
                          Navigator.of(ctx).pop();
                          _triggerGiftBanner(
                            '${g['emoji']} ${widget.store.currentUser?.name ?? 'You'} sent ${g['name']} x$combo ($totalCost 💎)',
                          );
                          await widget.store.performVoiceLoungeAction(<String, dynamic>{
                            'action': 'send_gift',
                            'recipientSeatIndex': selectedSeat,
                            'giftName': '${g['emoji']} ${g['name']} x$combo',
                            'diamonds': totalCost,
                            'pkSide': selectedSeat.isEven ? 'left' : 'right',
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(g['emoji'] as String, style: const TextStyle(fontSize: 24)),
                              const SizedBox(height: 2),
                              Text(
                                g['name'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: c.textPrimary, fontSize: 11),
                              ),
                              Text(
                                '💎 $totalCost',
                                style: TextStyle(
                                  color: c.accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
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
      ),
    );
  }

  void _showToolboxSheet() {
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.72,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Voice Lounge Tools & Features',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _toolGrid(ctx, <Widget>[
                  _toolTile(Icons.graphic_eq_rounded, 'Voice FX', () {
                    Navigator.pop(ctx);
                    _showVoiceEffectsSheet();
                  }),
                  _toolTile(Icons.music_note_rounded, 'BGM Player', () {
                    Navigator.pop(ctx);
                    _showBgmSheet();
                  }),
                  _toolTile(Icons.volume_up_rounded, 'Soundboard', () {
                    Navigator.pop(ctx);
                    _showSoundboardSheet();
                  }),
                  _toolTile(Icons.queue_music_rounded, 'Mic Queue', () {
                    Navigator.pop(ctx);
                    _showMicQueueSheet();
                  }),
                  _toolTile(Icons.redeem_rounded, 'Red Packet', () {
                    Navigator.pop(ctx);
                    _showDropRedPacketDialog();
                  }),
                  _toolTile(Icons.casino_rounded, 'Mini Games', () {
                    Navigator.pop(ctx);
                    _showMiniGamesSheet();
                  }),
                  _toolTile(Icons.flash_on_rounded, 'PK Battle', () {
                    Navigator.pop(ctx);
                    _showPkDialog();
                  }),
                  _toolTile(Icons.palette_rounded, 'Themes', () {
                    Navigator.pop(ctx);
                    _showThemesSheet();
                  }),
                  _toolTile(Icons.security_rounded, 'Lock & Filter', () {
                    Navigator.pop(ctx);
                    _showSecuritySheet();
                  }),
                  _toolTile(Icons.workspace_premium_rounded, 'SVIP & Levels', () {
                    Navigator.pop(ctx);
                    _showSvipSheet();
                  }),
                  _toolTile(Icons.event_available_rounded, 'Missions', () {
                    Navigator.pop(ctx);
                    _showMissionsSheet();
                  }),
                  _toolTile(Icons.groups_rounded, 'Fan & Family', () {
                    Navigator.pop(ctx);
                    _showSocialClubSheet();
                  }),
                  _toolTile(Icons.calendar_month_rounded, 'Schedule', () {
                    Navigator.pop(ctx);
                    _showScheduleSheet();
                  }),
                  _toolTile(Icons.share_rounded, 'Share & QR', () {
                    Navigator.pop(ctx);
                    _showShareSheet();
                  }),
                  _toolTile(Icons.flag_rounded, 'Report', () {
                    Navigator.pop(ctx);
                    _showToast('Report submitted to CalyxChat safety team.');
                  }),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolGrid(BuildContext ctx, List<Widget> children) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.15,
      children: children,
    );
  }

  Widget _toolTile(IconData icon, String label, VoidCallback onTap) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: c.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(icon, color: c.accent, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showVoiceEffectsSheet() {
    final List<String> fx = <String>[
      'Natural',
      'Studio Reverb',
      'Deep Voice',
      'Chipmunk',
      'Robot',
      'Noise Cancel',
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: fx.map((String e) {
            final bool sel = widget.store.voiceLounge.voiceEffect == e;
            return ListTile(
              leading: Icon(sel ? Icons.check_circle : Icons.graphic_eq_rounded),
              title: Text(e),
              onTap: () async {
                Navigator.pop(ctx);
                await widget.store.performVoiceLoungeAction(<String, dynamic>{
                  'action': 'set_voice_effect',
                  'voiceEffect': e,
                });
                _showToast('Voice FX set to $e');
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showBgmSheet() {
    final List<String> tracks = <String>[
      'Chill Lo-fi',
      'Sufi Ambient',
      'Acoustic Guitar',
      'Night Rain',
      'Party Beat',
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) {
          final VoiceLounge l = widget.store.voiceLounge;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Text(
                        'Room BGM Player',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      Switch(
                        value: l.bgmPlaying,
                        onChanged: (bool v) async {
                          await widget.store.performVoiceLoungeAction(<String, dynamic>{
                            'action': 'set_bgm',
                            'bgmPlaying': v,
                          });
                          setLocal(() {});
                        },
                      ),
                    ],
                  ),
                  Slider(
                    value: l.bgmVolume,
                    onChanged: (double v) async {
                      await widget.store.performVoiceLoungeAction(<String, dynamic>{
                        'action': 'set_bgm',
                        'bgmVolume': v,
                      });
                      setLocal(() {});
                    },
                  ),
                  ...tracks.map((String t) => ListTile(
                        title: Text(t),
                        trailing: l.bgmTitle == t ? const Icon(Icons.check) : null,
                        onTap: () async {
                          await widget.store.performVoiceLoungeAction(<String, dynamic>{
                            'action': 'set_bgm',
                            'bgmTitle': t,
                            'bgmPlaying': true,
                          });
                          setLocal(() {});
                        },
                      )),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSoundboardSheet() {
    final List<Map<String, String>> sounds = <Map<String, String>>[
      <String, String>{'label': 'Clap 👏', 'emoji': '👏'},
      <String, String>{'label': 'Laugh 😂', 'emoji': '😂'},
      <String, String>{'label': 'Drum 🥁', 'emoji': '🥁'},
      <String, String>{'label': 'Airhorn 📢', 'emoji': '📢'},
      <String, String>{'label': 'Heart ❤️', 'emoji': '❤️'},
      <String, String>{'label': 'Fire 🔥', 'emoji': '🔥'},
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: sounds.map((Map<String, String> s) {
              return ActionChip(
                label: Text(s['label']!),
                onPressed: () {
                  Navigator.pop(ctx);
                  _triggerReaction(s['emoji']!);
                  widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'send_chat',
                    'text': 'played sound ${s['label']}',
                  });
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showMicQueueSheet() {
    final VoiceLounge l = widget.store.voiceLounge;
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Mic Queue (${l.micQueueIds.length})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              if (l.micQueueIds.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No users waiting in mic queue.'),
                )
              else
                ...l.micQueueIds.map((String uid) {
                  final Contact? u = l.speakers
                      .where((Contact c) => c.id == uid)
                      .cast<Contact?>()
                      .firstOrNull;
                  return ListTile(
                    title: Text(u?.name ?? uid),
                    trailing: _isHostOrAdmin
                        ? FilledButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await widget.store.performVoiceLoungeAction(<String, dynamic>{
                                'action': 'accept_mic_request',
                                'userId': uid,
                              });
                            },
                            child: const Text('Accept'),
                          )
                        : null,
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDropRedPacketDialog() async {
    int total = 100;
    int claims = 5;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Drop Red Packet (Lucky Bag)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('Total Diamonds: 💎 $total'),
              Slider(
                min: 20,
                max: 500,
                divisions: 12,
                value: total.toDouble(),
                onChanged: (double v) => setLocal(() => total = v.round()),
              ),
              Text('Max Winners: $claims'),
              Slider(
                min: 2,
                max: 20,
                divisions: 18,
                value: claims.toDouble(),
                onChanged: (double v) => setLocal(() => claims = v.round()),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (widget.store.loungeDiamonds < total) {
                  _showToast('Not enough Diamonds!');
                  return;
                }
                Navigator.pop(ctx);
                await widget.store.performVoiceLoungeAction(<String, dynamic>{
                  'action': 'drop_red_packet',
                  'totalDiamonds': total,
                  'maxClaims': claims,
                });
              },
              child: const Text('Drop 🧧'),
            ),
          ],
        ),
      ),
    );
  }

  void _showMiniGamesSheet() {
    final math.Random rng = math.Random();
    final List<String> truthOrDare = <String>[
      'Truth: Kis friend par sabse zyada bharosa hai?',
      'Dare: 15 second koi pasandeeda shayari ya gaana sunao!',
      'Truth: Aaj ka sabse acha lamha kya tha?',
      'Dare: Room ke kisi ek speaker ko compliment do!',
    ];
    final List<String> wheel = <String>[
      '💎 +20 Bonus',
      '🎤 Sing 1 Line',
      '👏 Room Clap',
      '🎲 Roll Again',
      '🌹 Send a Rose',
      '👑 King of Seat',
    ];
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'In-Room Mini Games',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Icons.casino_rounded),
                title: const Text('Roll Dice (Ludo)'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final int n = rng.nextInt(6) + 1;
                  await widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'send_chat',
                    'text': '🎲 rolled a $n!',
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.explore_rounded),
                title: const Text('Spin Lucky Wheel'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final String res = wheel[rng.nextInt(wheel.length)];
                  await widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'send_chat',
                    'text': '🎡 Lucky Wheel landed on: $res',
                  });
                },
              ),
              ListTile(
                leading: const Icon(Icons.psychology_rounded),
                title: const Text('Truth or Dare'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final String q = truthOrDare[rng.nextInt(truthOrDare.length)];
                  await widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'send_chat',
                    'text': '🎯 $q',
                  });
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPkDialog() async {
    final VoiceLounge l = widget.store.voiceLounge;
    if (l.pk?.active == true) {
      await widget.store.performVoiceLoungeAction(<String, dynamic>{
        'action': 'stop_pk',
      });
      return;
    }
    await widget.store.performVoiceLoungeAction(<String, dynamic>{
      'action': 'start_pk',
      'leftLabel': 'Team Emerald',
      'rightLabel': 'Team Gold',
      'durationSeconds': 180,
    });
  }

  void _showThemesSheet() {
    final Map<String, String> themes = <String, String>{
      'emerald': 'Emerald Night',
      'royal_gold': 'Royal Gold',
      'neon_party': 'Neon Party',
      'sunset': 'Cozy Sunset',
      'eid_night': 'Starlight Night',
    };
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ...themes.entries.map((MapEntry<String, String> e) => ListTile(
                  leading: const Icon(Icons.palette_rounded),
                  title: Text(e.value),
                  trailing: widget.store.voiceLounge.themeId == e.key
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () async {
                    Navigator.pop(ctx);
                    await widget.store.performVoiceLoungeAction(<String, dynamic>{
                      'action': 'set_theme',
                      'themeId': e.key,
                    });
                  },
                )),
            ListTile(
              leading: const Icon(Icons.image_rounded),
              title: const Text('Pick Custom Wallpaper'),
              onTap: () async {
                Navigator.pop(ctx);
                final FilePickerResult? res =
                    await FilePicker.platform.pickFiles(type: FileType.image);
                if (res != null && res.files.single.path != null) {
                  await widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'set_custom_wallpaper',
                    'path': res.files.single.path!,
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showSecuritySheet() {
    final VoiceLounge l = widget.store.voiceLounge;
    final TextEditingController pinCtrl = TextEditingController(text: l.pinCode);
    final TextEditingController wordsCtrl =
        TextEditingController(text: l.blockedWords.join(', '));
    int slow = l.slowModeSeconds;
    bool friendsOnly = l.friendsOnly;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              16 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  'Room Security & Moderation',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '4-Digit PIN Lock (empty = unlocked)',
                  ),
                ),
                SwitchListTile(
                  title: const Text('Friends Only Mode'),
                  value: friendsOnly,
                  onChanged: (bool v) => setLocal(() => friendsOnly = v),
                ),
                Row(
                  children: <Widget>[
                    const Text('Slow Mode: '),
                    const Spacer(),
                    DropdownButton<int>(
                      value: slow,
                      items: const <DropdownMenuItem<int>>[
                        DropdownMenuItem<int>(value: 0, child: Text('Off')),
                        DropdownMenuItem<int>(value: 3, child: Text('3s')),
                        DropdownMenuItem<int>(value: 5, child: Text('5s')),
                        DropdownMenuItem<int>(value: 10, child: Text('10s')),
                      ],
                      onChanged: (int? v) => setLocal(() => slow = v ?? 0),
                    ),
                  ],
                ),
                TextField(
                  controller: wordsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Blocked Words (comma separated)',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await widget.store.performVoiceLoungeAction(<String, dynamic>{
                      'action': 'set_security',
                      'pinCode': pinCtrl.text.trim(),
                      'friendsOnly': friendsOnly,
                      'slowModeSeconds': slow,
                      'blockedWords': wordsCtrl.text
                          .split(',')
                          .map((String e) => e.trim())
                          .where((String e) => e.isNotEmpty)
                          .toList(),
                    });
                    _showToast('Room security updated!');
                  },
                  child: const Text('Save Settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSvipSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'SVIP ${widget.store.loungeSvipLevel} · Wealth Lv.${widget.store.loungeWealthLevel}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                SwitchListTile(
                  title: const Text('Invisible / Mystery Entry'),
                  value: widget.store.loungeInvisibleEntry,
                  onChanged: (bool v) {
                    widget.store.setLoungeInvisibleEntry(v);
                    setLocal(() {});
                  },
                ),
                const Text('Select SVIP Tier (Free Test Preview)'),
                Slider(
                  min: 0,
                  max: 10,
                  divisions: 10,
                  value: widget.store.loungeSvipLevel.toDouble(),
                  onChanged: (double v) {
                    widget.store.setLoungeSvip(v.round());
                    setLocal(() {});
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMissionsSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Daily Check-in & Missions',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: List<Widget>.generate(7, (int i) {
                    final int day = i + 1;
                    final bool done = widget.store.loungeCheckInDays.contains(day);
                    return ActionChip(
                      label: Text(done ? 'D$day ✓' : 'D$day +${day * 15}💎'),
                      onPressed: () {
                        if (widget.store.claimLoungeCheckIn(day)) {
                          setLocal(() {});
                          _showToast('Claimed Day $day reward!');
                        }
                      },
                    );
                  }),
                ),
                const Divider(height: 18),
                ListTile(
                  title: const Text('Join Voice Lounge'),
                  subtitle: const Text('Reward: +30 Diamonds'),
                  trailing: FilledButton(
                    onPressed: widget.store.loungeMissionsClaimed.contains('m_join')
                        ? null
                        : () {
                            widget.store.claimLoungeMission('m_join', 30);
                            setLocal(() {});
                          },
                    child: Text(
                      widget.store.loungeMissionsClaimed.contains('m_join')
                          ? 'Claimed'
                          : 'Claim',
                    ),
                  ),
                ),
                ListTile(
                  title: const Text('Send a Room Message'),
                  subtitle: const Text('Reward: +25 Diamonds'),
                  trailing: FilledButton(
                    onPressed: widget.store.loungeMissionsClaimed.contains('m_chat')
                        ? null
                        : () {
                            widget.store.claimLoungeMission('m_chat', 25);
                            setLocal(() {});
                          },
                    child: Text(
                      widget.store.loungeMissionsClaimed.contains('m_chat')
                          ? 'Claimed'
                          : 'Claim',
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

  void _showSocialClubSheet() {
    final VoiceLounge l = widget.store.voiceLounge;
    final TextEditingController famCtrl =
        TextEditingController(text: l.familyName);
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.favorite_rounded),
                title: Text('Host Fan Club (${l.fanClubMembers.length} members)'),
                trailing: FilledButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await widget.store.performVoiceLoungeAction(<String, dynamic>{
                      'action': 'join_fan_club',
                    });
                    _showToast('Joined Host Fan Club! FAN badge unlocked.');
                  },
                  child: const Text('Join Club'),
                ),
              ),
              const Divider(),
              Text('Family / Clan: ${l.familyName} (${l.familyPoints} pts)'),
              TextField(
                controller: famCtrl,
                decoration: const InputDecoration(labelText: 'Family Name'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'set_family',
                    'familyName': famCtrl.text.trim(),
                    'addPoints': 50,
                  });
                },
                child: const Text('Update Family (+50 pts)'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showScheduleSheet() {
    final TextEditingController titleCtrl = TextEditingController();
    final VoiceLounge l = widget.store.voiceLounge;
    showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Scheduled Voice Lounge Events',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              ...l.scheduledEvents.map((VoiceLoungeEvent ev) => ListTile(
                    leading: const Icon(Icons.event_rounded),
                    title: Text(ev.title),
                    subtitle: Text('Host: ${ev.hostName}'),
                  )),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'New Event Title'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () async {
                  final String t = titleCtrl.text.trim();
                  if (t.isEmpty) return;
                  Navigator.pop(ctx);
                  await widget.store.performVoiceLoungeAction(<String, dynamic>{
                    'action': 'schedule_event',
                    'title': t,
                    'scheduledAtMs':
                        DateTime.now().add(const Duration(hours: 2)).millisecondsSinceEpoch,
                  });
                },
                child: const Text('Schedule Event (+2h)'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showShareSheet() {
    final CalyxColors c = context.calyx;
    final List<Contact> friends =
        widget.store.contacts.where((Contact ct) => !ct.isGroup).toList();
    final Set<String> sent = <String>{};
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.6,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  Text(
                    'Invite Friends to ${widget.store.voiceLounge.title}',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: friends.length,
                      itemBuilder: (BuildContext _, int i) {
                        final Contact ct = friends[i];
                        final bool isSent = sent.contains(ct.id);
                        return ListTile(
                          leading: CalyxAvatar(
                            contact: ct,
                            radius: 20,
                            showOnlineDot: true,
                          ),
                          title: Text(ct.name),
                          trailing: FilledButton(
                            onPressed: isSent
                                ? null
                                : () async {
                                    await widget.store.selectContactById(ct.id);
                                    final String cid =
                                        widget.store.selectedConversationId;
                                    if (cid.isNotEmpty) {
                                      widget.store.sendTextMessage(
                                        cid,
                                        '🎙️ Join me in CalyxChat Voice Lounge: "${widget.store.voiceLounge.title}" — https://calyxchat-app.cloud.run/',
                                      );
                                    }
                                    setLocal(() => sent.add(ct.id));
                                  },
                            child: Text(isSent ? 'Sent ✓' : 'Invite'),
                          ),
                        );
                      },
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(
                        const ClipboardData(
                          text: 'https://calyxchat-app.cloud.run/',
                        ),
                      );
                      Navigator.pop(ctx);
                      _showToast('Voice Lounge link copied!');
                    },
                    icon: const Icon(Icons.link_rounded),
                    label: const Text('Copy Invite Link'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final VoiceLounge l = widget.store.voiceLounge;
        if (l.pinCode.isNotEmpty && !_pinUnlocked && !_isHostOrAdmin) {
          return _buildPinGate(l.pinCode);
        }

        final List<VoiceLoungeSeat> seats = l.seats.take(l.seatCount).toList();
        final String myId = widget.store.currentUser?.id ?? '';
        final bool inQueue = l.micQueueIds.contains(myId);
        final int columns = l.seatCount >= 12 ? 4 : 4;

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: _themeGradient(l.themeId),
              ),
            ),
            child: SafeArea(
              child: Stack(
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      // Top Bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: GestureDetector(
                                onTap: _isHostOrAdmin ? _showRenameDialog : null,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            l.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Lv.${l.roomLevel}',
                                            style: const TextStyle(
                                              color: Colors.amberAccent,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      'ID: ${l.id} · ${l.seatCount} Seats · ${l.voiceEffect}',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_isHostOrAdmin)
                              PopupMenuButton<int>(
                                icon: const Icon(Icons.grid_view_rounded, color: Colors.white),
                                tooltip: 'Seat Layout',
                                onSelected: (int count) {
                                  widget.store.performVoiceLoungeAction(<String, dynamic>{
                                    'action': 'set_seat_count',
                                    'seatCount': count,
                                  });
                                },
                                itemBuilder: (_) => const <PopupMenuEntry<int>>[
                                  PopupMenuItem<int>(value: 8, child: Text('8 Seats')),
                                  PopupMenuItem<int>(value: 12, child: Text('12 Seats')),
                                  PopupMenuItem<int>(value: 16, child: Text('16 Seats')),
                                ],
                              ),
                            InkWell(
                              onTap: _showAudienceSheet,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  '👥 ${l.listenerCount}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                widget.store.setLoungeMinimized(true);
                                Navigator.of(context).pop();
                              },
                              icon: const Icon(
                                Icons.picture_in_picture_alt_rounded,
                                color: Colors.white,
                              ),
                              tooltip: 'Minimize',
                            ),
                            IconButton(
                              onPressed: () async {
                                await widget.store.toggleVoiceLoungeJoin();
                                if (context.mounted) Navigator.of(context).pop();
                              },
                              icon: const Icon(Icons.power_settings_new_rounded, color: Colors.redAccent),
                              tooltip: 'Leave',
                            ),
                          ],
                        ),
                      ),

                      // Pinned Notice + Treasure Box + BGM
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: InkWell(
                                onTap: _isHostOrAdmin ? _showNoticeDialog : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.09),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '📌 ${l.notice}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () {
                                if (l.treasureProgress >= 100) {
                                  widget.store.addFreeTestDiamonds(50);
                                  widget.store.performVoiceLoungeAction(<String, dynamic>{
                                    'action': 'claim_treasure',
                                  });
                                  _showToast('Treasure Box opened! +50 💎');
                                } else {
                                  _showToast('Treasure Box ${l.treasureProgress}% charged');
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: l.treasureProgress >= 100
                                      ? Colors.amber
                                      : Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '🎁 ${l.treasureProgress}%',
                                  style: TextStyle(
                                    color: l.treasureProgress >= 100
                                        ? Colors.black
                                        : Colors.amberAccent,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (l.bgmPlaying)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.music_note_rounded,
                                  color: Colors.greenAccent, size: 15),
                              const SizedBox(width: 4),
                              Text(
                                'BGM: ${l.bgmTitle} (${(l.bgmVolume * 100).round()}%)',
                                style: const TextStyle(
                                  color: Colors.greenAccent,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),

                      if (l.pk?.active == true)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                          child: _buildPkBar(l.pk!),
                        ),

                      // Seats Grid
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: seats.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 0.88,
                          ),
                          itemBuilder: (BuildContext _, int i) =>
                              _buildSeatTile(seats[i]),
                        ),
                      ),

                      // Active Red Packets
                      if (l.redPackets.any((VoiceLoungeRedPacket p) =>
                          p.remainingDiamonds > 0 &&
                          !p.claimedUserIds.contains(myId)))
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            children: l.redPackets
                                .where((VoiceLoungeRedPacket p) =>
                                    p.remainingDiamonds > 0 &&
                                    !p.claimedUserIds.contains(myId))
                                .map((VoiceLoungeRedPacket p) {
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ActionChip(
                                  backgroundColor: Colors.redAccent,
                                  label: Text(
                                    '🧧 ${p.senderName} (${p.remainingDiamonds} 💎)',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  onPressed: () {
                                    widget.store.addFreeTestDiamonds(15);
                                    widget.store.performVoiceLoungeAction(<String, dynamic>{
                                      'action': 'claim_red_packet',
                                      'packetId': p.id,
                                    });
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),

                      // Live Chat Feed
                      Expanded(
                        child: ListView.builder(
                          controller: _chatScroll,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          itemCount: l.messages.length,
                          itemBuilder: (BuildContext _, int i) {
                            final VoiceLoungeChatMsg m = l.messages[i];
                            if (m.isSystem) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Text(
                                  m.text,
                                  style: const TextStyle(
                                    color: Colors.amberAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              );
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: RichText(
                                text: TextSpan(
                                  children: <InlineSpan>[
                                    TextSpan(
                                      text: '[Lv.${m.wealthLevel}] ',
                                      style: const TextStyle(
                                        color: Colors.cyanAccent,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (m.svipLevel > 0)
                                      TextSpan(
                                        text: '[SVIP${m.svipLevel}] ',
                                        style: const TextStyle(
                                          color: Colors.amberAccent,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    if (m.fanBadge.isNotEmpty)
                                      TextSpan(
                                        text: '[${m.fanBadge}] ',
                                        style: const TextStyle(
                                          color: Colors.pinkAccent,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    TextSpan(
                                      text: '${m.senderName}: ',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    TextSpan(
                                      text: m.text,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // Bottom Control Bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: TextField(
                                        controller: _chatCtrl,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                        onSubmitted: (_) => _sendChat(),
                                        decoration: const InputDecoration(
                                          hintText: 'Say something...',
                                          hintStyle: TextStyle(color: Colors.white54),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          isDense: true,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: _sendChat,
                                      icon: const Icon(
                                        Icons.send_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              onPressed: widget.store.toggleLoungeMute,
                              icon: Icon(
                                widget.store.isLoungeMuted
                                    ? Icons.mic_off_rounded
                                    : Icons.mic_rounded,
                                color: widget.store.isLoungeMuted
                                    ? Colors.redAccent
                                    : Colors.greenAccent,
                              ),
                              tooltip: 'Mic Mute/Unmute',
                            ),
                            IconButton(
                              onPressed: () {
                                widget.store.performVoiceLoungeAction(<String, dynamic>{
                                  'action': inQueue
                                      ? 'cancel_mic_request'
                                      : 'request_mic',
                                });
                              },
                              icon: Icon(
                                Icons.pan_tool_rounded,
                                color: inQueue ? Colors.amberAccent : Colors.white,
                              ),
                              tooltip: 'Raise Hand / Mic Queue',
                            ),
                            IconButton(
                              onPressed: () => _showGiftSheet(),
                              icon: const Icon(
                                Icons.card_giftcard_rounded,
                                color: Colors.pinkAccent,
                              ),
                              tooltip: 'Gifts & Diamonds',
                            ),
                            IconButton(
                              onPressed: _showToolboxSheet,
                              icon: const Icon(
                                Icons.apps_rounded,
                                color: Colors.white,
                              ),
                              tooltip: 'All 30+ Tools',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_giftBanner.isNotEmpty)
                    Positioned(
                      top: 64,
                      left: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: <Color>[Colors.pinkAccent, Colors.deepPurple],
                          ),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          _giftBanner,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  if (_reactionBurst.isNotEmpty)
                    Center(
                      child: Text(
                        _reactionBurst,
                        style: const TextStyle(fontSize: 64),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPkBar(VoiceLoungePk pk) {
    final int total = (pk.leftPoints + pk.rightPoints).clamp(1, 99999999);
    final double ratio = (pk.leftPoints / total).clamp(0.1, 0.9);
    final int secsLeft = ((pk.endsAtMs - DateTime.now().millisecondsSinceEpoch) ~/ 1000)
        .clamp(0, 9999);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '${pk.leftLabel}: ${pk.leftPoints}',
                style: const TextStyle(
                  color: Colors.greenAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'PK ${secsLeft}s',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '${pk.rightLabel}: ${pk.rightPoints}',
                style: const TextStyle(
                  color: Colors.amberAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              backgroundColor: Colors.amber,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.greenAccent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeatTile(VoiceLoungeSeat seat) {
    final Contact? u = seat.user;
    final int timerLeft = seat.timerEndsAtMs > 0
        ? ((seat.timerEndsAtMs - DateTime.now().millisecondsSinceEpoch) ~/ 1000)
            .clamp(0, 9999)
        : 0;
    return InkWell(
      onTap: () {
        if (u != null) {
          _showProfilePopup(u, seat: seat);
          return;
        }
        if (seat.isLocked) {
          if (_isHostOrAdmin) {
            widget.store.performVoiceLoungeAction(<String, dynamic>{
              'action': 'toggle_seat_lock',
              'seatIndex': seat.index,
            });
          } else {
            _showToast('Seat is locked by Host.');
          }
          return;
        }
        widget.store.performVoiceLoungeAction(<String, dynamic>{
          'action': 'take_seat',
          'seatIndex': seat.index,
        });
      },
      onLongPress: () {
        if (_isHostOrAdmin && u == null) {
          widget.store.performVoiceLoungeAction(<String, dynamic>{
            'action': 'toggle_seat_lock',
            'seatIndex': seat.index,
          });
        }
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: seat.isHost
                        ? Colors.amberAccent
                        : (seat.isSpeaking
                            ? Colors.greenAccent
                            : Colors.white24),
                    width: 2,
                  ),
                ),
                child: u != null
                    ? CalyxAvatar(contact: u, radius: 22)
                    : CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white10,
                        child: Icon(
                          seat.isLocked ? Icons.lock_rounded : Icons.add_rounded,
                          color: Colors.white54,
                          size: 18,
                        ),
                      ),
              ),
              if (u != null && seat.isMuted)
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 8,
                    backgroundColor: Colors.redAccent,
                    child: Icon(Icons.mic_off, size: 10, color: Colors.white),
                  ),
                ),
              if (timerLeft > 0)
                Positioned(
                  top: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${timerLeft}s',
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 9),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            u != null
                ? u.name.split(' ').first
                : (seat.isLocked ? 'Locked' : 'Seat ${seat.index + 1}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 10.5),
          ),
          if (seat.diamondsReceived > 0)
            Text(
              '💎 ${seat.diamondsReceived}',
              style: const TextStyle(color: Colors.amberAccent, fontSize: 9.5),
            ),
        ],
      ),
    );
  }

  Widget _buildPinGate(String expectedPin) {
    final TextEditingController ctrl = TextEditingController();
    return Scaffold(
      appBar: AppBar(title: const Text('Room Locked')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.lock_rounded, size: 48),
              const SizedBox(height: 12),
              const Text('Enter Room PIN to join Voice Lounge'),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                decoration: const InputDecoration(labelText: '4-Digit PIN'),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  if (ctrl.text.trim() == expectedPin) {
                    setState(() => _pinUnlocked = true);
                  } else {
                    _showToast('Wrong PIN');
                  }
                },
                child: const Text('Unlock Room'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

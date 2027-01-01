import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'live_room_screen.dart';
import 'call_screen.dart';

class CallsScreen extends StatefulWidget {
  const CallsScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<CallsScreen> createState() => _CallsScreenState();
}

class _CallsScreenState extends State<CallsScreen> {
  bool _isSearching = false;
  String _searchQuery = '';
  String _callFilter = 'All';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final CalyxStore store = widget.store;
    final Contact? primary = store.contacts.firstOrNull;
    final Contact? group =
        store.contacts.where((Contact item) => item.isGroup).firstOrNull ??
        primary;

    final List<CallRecord> filteredRecords = store.callRecords.where((r) {
      final bool matchesQuery =
          _searchQuery.trim().isEmpty ||
          r.contact.name.toLowerCase().contains(
            _searchQuery.trim().toLowerCase(),
          );
      if (!matchesQuery) return false;
      return switch (_callFilter) {
        'Missed' => r.isMissed,
        'Voice' => !r.isVideo,
        'Video' => r.isVideo,
        'Incoming' => r.isIncoming && !r.isMissed && !r.isRejected,
        'Outgoing' => !r.isIncoming && !r.isRejected,
        'Rejected' => r.isRejected,
        _ => true,
      };
    }).toList();
    final VoiceLounge lounge = store.voiceLounge;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Top Bar: Logo + Calls + New pill + Avatar + Search/Menu
              Row(
                children: <Widget>[
                  const CalyxBrandLogo(iconSize: 30, showWordmark: false),
                  const SizedBox(width: 10),
                  Text(
                    'Calls',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _isSearching = !_isSearching;
                        if (!_isSearching) {
                          _searchQuery = '';
                          _searchCtrl.clear();
                        }
                      });
                    },
                    icon: Icon(
                      Icons.search_rounded,
                      color: c.textSecondary,
                      size: 20,
                    ),
                    tooltip: 'Search call history',
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: c.textSecondary,
                      size: 20,
                    ),
                    color: c.surface,
                    padding: EdgeInsets.zero,
                    onSelected: (String value) {
                      if (value == 'clear') {
                        store.clearCallLog();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Call log cleared')),
                        );
                      } else if (value == 'scheduled') {
                        _showScheduledCallsDialog(context);
                      } else if (value == 'schedule_new') {
                        _showScheduleCallDialog(context);
                      } else if (value == 'dialpad') {
                        _showDialpadDialog(context);
                      } else if (value == 'call_link') {
                        _showCreateCallLinkDialog(context);
                      } else if (value == 'settings') {
                        _showCallSettingsDialog(context);
                      }
                    },
                    itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
                      PopupMenuItem<String>(
                        value: 'schedule_new',
                        child: Text(
                          'Schedule a call',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'scheduled',
                        child: Text(
                          'Scheduled calls (${store.scheduledCalls.length})',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'dialpad',
                        child: Text(
                          'Keypad',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'call_link',
                        child: Text(
                          'Create call link',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'settings',
                        child: Text(
                          'Call settings',
                          style: TextStyle(color: c.textPrimary),
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem<String>(
                        value: 'clear',
                        child: Text(
                          'Clear call log',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 2),
                  InkWell(
                    onTap: () => store.setSection(AppSection.profile),
                    borderRadius: BorderRadius.circular(18),
                    child: CalyxCircleImage(
                      path: store.currentUserAvatarUrl,
                      size: 32,
                    ),
                  ),
                ],
              ),
              if (_isSearching) ...<Widget>[
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: (String v) => setState(() => _searchQuery = v),
                  style: TextStyle(color: c.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Search call history...',
                    prefixIcon: Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              // 3 Quick Launch Cards: HD Voice, HD Video, Live Voice Room
              Row(
                children: <Widget>[
                  Expanded(
                    child: _CallQuickCard(
                      icon: Icons.call_outlined,
                      title: 'HD Voice',
                      subtitle: 'Select contact',
                      onTap: () =>
                          _showNewCallPicker(context, modeFilter: 'voice'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CallQuickCard(
                      icon: Icons.videocam_outlined,
                      title: 'HD Video',
                      subtitle: 'Select contact',
                      onTap: () =>
                          _showNewCallPicker(context, modeFilter: 'video'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CallQuickCard(
                      icon: Icons.podcasts_rounded,
                      title: 'Live Voice',
                      subtitle: store.activeLiveRoom != null
                          ? 'In Live Room'
                          : '${store.liveRooms.length} Rooms',
                      highlighted: store.activeLiveRoom != null,
                      onTap: () => _showLiveRoomPicker(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Compact Live Room Bar
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.accent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.podcasts_rounded,
                        color: c.accent,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            store.activeLiveRoom?.title ?? 'Calyx Live Lounge',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            store.activeLiveRoom != null
                                ? '${store.activeLiveRoom!.participantCount} live · Tap to open'
                                : '${store.liveRooms.length} active rooms · Voice, Video, 9-Seat & PK',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        if (store.activeLiveRoom != null) {
                          openActiveLiveRoom(context, store);
                        } else {
                          showLiveLobbySheet(context, store);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: c.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        store.activeLiveRoom != null ? 'Open' : 'Enter Live',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Filter Chips: All, Missed, Voice, Video (+ Incoming, Outgoing, Rejected)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      <String>[
                        'All',
                        'Missed',
                        'Voice',
                        'Video',
                        'Incoming',
                        'Outgoing',
                        'Rejected',
                      ].map((String f) {
                        final bool selected = _callFilter == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () => setState(() => _callFilter = f),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected ? c.accent : c.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected ? c.accent : c.cardBorder,
                                ),
                              ),
                              child: Text(
                                f,
                                style: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : c.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'RECENT CALLS',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
            children: <Widget>[
              if (filteredRecords.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Center(
                    child: Text(
                      'No ${_callFilter == 'All' ? '' : '${_callFilter.toLowerCase()} '}calls yet.',
                      style: TextStyle(color: c.textSecondary, fontSize: 13.5),
                    ),
                  ),
                ),
              ...filteredRecords.map((CallRecord rec) {
                final Contact liveContact =
                    store.contacts
                        .where((Contact ct) => ct.id == rec.contact.id)
                        .firstOrNull ??
                    rec.contact;
                final IconData statusIcon = rec.isRejected
                    ? Icons.phone_disabled_rounded
                    : (rec.isMissed
                          ? Icons.call_missed_rounded
                          : (rec.isIncoming
                                ? Icons.call_received_rounded
                                : Icons.call_made_rounded));
                final Color statusColor = rec.isRejected
                    ? Colors.orangeAccent
                    : (rec.isMissed ? c.danger : c.accent);
                return InkWell(
                  onTap: () => _showCallInfoSheet(context, rec),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: <Widget>[
                        CalyxAvatar(contact: liveContact, radius: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      rec.contact.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: (rec.isMissed || rec.isRejected)
                                            ? statusColor
                                            : c.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      rec.statusLabel,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: <Widget>[
                                  Icon(
                                    statusIcon,
                                    size: 13,
                                    color: statusColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      '${rec.timeLabel} · ${rec.durationLabel}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CallScreen(
                                  contact: rec.contact,
                                  store: store,
                                  initialMode: rec.isGroup
                                      ? CallMode.groupVideo
                                      : (rec.isVideo
                                            ? CallMode.video
                                            : CallMode.voice),
                                ),
                              ),
                            );
                          },
                          icon: Icon(
                            rec.isVideo
                                ? Icons.videocam_rounded
                                : Icons.call_rounded,
                            color: c.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.lock_outline_rounded, color: c.accent, size: 14),
                const SizedBox(width: 6),
                Flexible(
                  child: RichText(
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                      children: <InlineSpan>[
                        const TextSpan(text: 'HD Spatial Audio · '),
                        TextSpan(
                          text: 'End-to-End Encrypted',
                          style: TextStyle(
                            color: c.textPrimary,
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
        ),
      ],
    );
  }

  Future<void> _showNewCallPicker(
    BuildContext context, {
    String? modeFilter,
  }) async {
    final CalyxColors c = context.calyx;
    final List<Contact> contacts = widget.store.contacts;
    final TextEditingController queryCtrl = TextEditingController();
    final String title = switch (modeFilter) {
      'voice' => 'HD Voice — Select Contact',
      'video' => 'HD Video — Select Contact',
      _ => 'Select Contact to Call',
    };
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            final String q = queryCtrl.text.trim().toLowerCase();
            final List<Contact> filtered = contacts.where((Contact ct) {
              if (q.isEmpty) return true;
              return ct.name.toLowerCase().contains(q) ||
                  ct.handle.toLowerCase().contains(q);
            }).toList();
            return AlertDialog(
              backgroundColor: c.surface,
              title: Text(title, style: TextStyle(color: c.textPrimary)),
              content: SizedBox(
                width: 340,
                height: 330,
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: queryCtrl,
                      onChanged: (_) => setLocal(() {}),
                      style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Search name or @handle...',
                        hintStyle: TextStyle(color: c.textSecondary),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: c.textSecondary,
                          size: 18,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: c.canvas,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                'No contacts found.',
                                style: TextStyle(color: c.textSecondary),
                              ),
                            )
                          : ListView.builder(
                              itemCount: filtered.length,
                              itemBuilder: (BuildContext _, int i) {
                                final Contact ct = filtered[i];
                                void startVoice() {
                                  Navigator.of(ctx).pop();
                                  widget.store.logCall(ct, isVideo: false);
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => CallScreen(
                                        contact: ct,
                                        store: widget.store,
                                        initialMode: CallMode.voice,
                                      ),
                                    ),
                                  );
                                }

                                void startVideo() {
                                  Navigator.of(ctx).pop();
                                  widget.store.logCall(
                                    ct,
                                    isVideo: true,
                                    isGroup: ct.isGroup,
                                  );
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => CallScreen(
                                        contact: ct,
                                        store: widget.store,
                                        initialMode: ct.isGroup
                                            ? CallMode.groupVideo
                                            : CallMode.video,
                                      ),
                                    ),
                                  );
                                }

                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CalyxAvatar(
                                    contact: ct,
                                    radius: 18,
                                    showOnlineDot: true,
                                  ),
                                  title: Text(
                                    ct.name,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    ct.handle,
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  onTap: modeFilter == 'voice'
                                      ? startVoice
                                      : (modeFilter == 'video'
                                            ? startVideo
                                            : null),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (modeFilter == null ||
                                          modeFilter == 'voice')
                                        IconButton(
                                          icon: Icon(
                                            Icons.call_rounded,
                                            color: c.accent,
                                          ),
                                          onPressed: startVoice,
                                        ),
                                      if (modeFilter == null ||
                                          modeFilter == 'video')
                                        IconButton(
                                          icon: Icon(
                                            Icons.videocam_rounded,
                                            color: c.accent,
                                          ),
                                          onPressed: startVideo,
                                        ),
                                    ],
                                  ),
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
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showLiveRoomPicker(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final TextEditingController queryCtrl = TextEditingController();
    await widget.store.refreshLiveRooms();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            final String q = queryCtrl.text.trim().toLowerCase();
            final List<LiveRoom> rooms = widget.store.liveRooms.where((
              LiveRoom r,
            ) {
              if (q.isEmpty) return true;
              return r.title.toLowerCase().contains(q) ||
                  r.hostName.toLowerCase().contains(q);
            }).toList();
            return AlertDialog(
              backgroundColor: c.surface,
              title: Text(
                'Live Voice Rooms',
                style: TextStyle(color: c.textPrimary),
              ),
              content: SizedBox(
                width: 340,
                height: 310,
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: queryCtrl,
                      onChanged: (_) => setLocal(() {}),
                      style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Search live voice rooms...',
                        hintStyle: TextStyle(color: c.textSecondary),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: c.textSecondary,
                          size: 18,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: c.canvas,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: rooms.isEmpty
                          ? Center(
                              child: Text(
                                'No active live rooms found.',
                                style: TextStyle(color: c.textSecondary),
                              ),
                            )
                          : ListView.builder(
                              itemCount: rooms.length,
                              itemBuilder: (BuildContext _, int i) {
                                final LiveRoom r = rooms[i];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: CircleAvatar(
                                    backgroundColor: c.accentSoft,
                                    child: Icon(
                                      r.mode == 'voice'
                                          ? Icons.mic_rounded
                                          : Icons.podcasts_rounded,
                                      color: c.accent,
                                    ),
                                  ),
                                  title: Text(
                                    r.title,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${r.hostName} · ${r.participantCount} in room',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  trailing: FilledButton(
                                    onPressed: () async {
                                      Navigator.of(ctx).pop();
                                      await widget.store.joinLiveRoomById(r.id);
                                      if (context.mounted) {
                                        openActiveLiveRoom(
                                          context,
                                          widget.store,
                                        );
                                      }
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: c.accent,
                                    ),
                                    child: const Text('Join'),
                                  ),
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
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showLiveLobbySheet(context, widget.store);
                  },
                  style: FilledButton.styleFrom(backgroundColor: c.accent),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Start Live Room'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showScheduleCallDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final TextEditingController titleCtrl = TextEditingController(
      text: 'Sync Call',
    );
    final TextEditingController timeCtrl = TextEditingController(
      text: 'Tomorrow · 10:00 AM',
    );
    bool isVideo = true;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bCtx, StateSetter setDState) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Schedule Call', style: TextStyle(color: c.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: titleCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'Call Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: timeCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: const InputDecoration(labelText: 'Date & Time'),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Video Call',
                  style: TextStyle(color: c.textPrimary),
                ),
                value: isVideo,
                onChanged: (bool v) => setDState(() => isVideo = v),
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
                widget.store.scheduleCall(
                  title: titleCtrl.text.trim().isEmpty
                      ? 'Scheduled Call'
                      : titleCtrl.text.trim(),
                  contactName:
                      widget.store.contacts.firstOrNull?.name ?? 'Team',
                  dateTimeLabel: timeCtrl.text.trim(),
                  isVideo: isVideo,
                );
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Call scheduled')));
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Schedule'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    timeCtrl.dispose();
  }

  Future<void> _showScheduledCallsDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final List<ScheduledCall> items = widget.store.scheduledCalls;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Scheduled Calls', style: TextStyle(color: c.textPrimary)),
        content: SizedBox(
          width: 340,
          height: 240,
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'No scheduled calls yet.',
                    style: TextStyle(color: c.textSecondary),
                  ),
                )
              : ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (BuildContext _, int i) {
                    final ScheduledCall sc = items[i];
                    return ListTile(
                      leading: Icon(
                        sc.isVideo
                            ? Icons.videocam_rounded
                            : Icons.call_rounded,
                        color: c.accent,
                      ),
                      title: Text(
                        sc.title,
                        style: TextStyle(color: c.textPrimary),
                      ),
                      subtitle: Text(
                        '${sc.contactName} · ${sc.dateTimeLabel}',
                        style: TextStyle(color: c.textSecondary, fontSize: 12),
                      ),
                    );
                  },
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

  Future<void> _showDialpadDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    final TextEditingController numCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text('Keypad Dialer', style: TextStyle(color: c.textPrimary)),
        content: TextField(
          controller: numCtrl,
          keyboardType: TextInputType.phone,
          autofocus: true,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 20,
            letterSpacing: 1.2,
          ),
          decoration: const InputDecoration(
            hintText: '+1 555 0199',
            prefixIcon: Icon(Icons.dialpad_rounded),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              final String num = numCtrl.text.trim();
              if (num.isEmpty) return;
              final Contact temp = Contact(
                id: 'dial_$num',
                name: num,
                handle: num,
                phone: num,
                bio: 'Direct Dial',
                statusText: 'Voice Call',
                avatarAsset: 'assets/avatars/elena.jpg',
              );
              Navigator.of(ctx).pop();
              widget.store.logCall(temp, isVideo: false);
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CallScreen(
                    contact: temp,
                    store: widget.store,
                    initialMode: CallMode.voice,
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.call_rounded, size: 18),
            label: const Text('Call'),
          ),
        ],
      ),
    );
    numCtrl.dispose();
  }

  Future<void> _showFavoritesDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AnimatedBuilder(
        animation: widget.store,
        builder: (BuildContext _, Widget? __) {
          final List<Contact> contacts = widget.store.contacts;
          return AlertDialog(
            backgroundColor: c.surface,
            title: Text(
              'Favorite Contacts',
              style: TextStyle(color: c.textPrimary),
            ),
            content: SizedBox(
              width: 340,
              height: 260,
              child: contacts.isEmpty
                  ? Center(
                      child: Text(
                        'No contacts available.',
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
                          trailing: IconButton(
                            icon: Icon(
                              ct.isFavorite
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: ct.isFavorite ? Colors.amber : c.textMuted,
                            ),
                            onPressed: () =>
                                widget.store.toggleFavoriteContact(ct.id),
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            widget.store.logCall(ct, isVideo: false);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => CallScreen(
                                  contact: ct,
                                  store: widget.store,
                                  initialMode: CallMode.voice,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showCreateCallLinkDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    bool isVideo = true;
    bool waitingRoom = true;
    CallLinkInfo? created;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext bCtx, StateSetter setDState) => AlertDialog(
          backgroundColor: c.surface,
          title: Text(
            'Create Call Link',
            style: TextStyle(color: c.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Video Call Link',
                  style: TextStyle(color: c.textPrimary),
                ),
                value: isVideo,
                onChanged: (bool v) => setDState(() => isVideo = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Waiting Room (Require approval)',
                  style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                ),
                value: waitingRoom,
                onChanged: (bool v) => setDState(() => waitingRoom = v),
              ),
              if (created != null) ...<Widget>[
                const SizedBox(height: 10),
                SelectableText(
                  created!.url,
                  style: TextStyle(
                    color: c.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
            ElevatedButton(
              onPressed: () {
                final CallLinkInfo link = widget.store.createCallLink(
                  isVideo: isVideo,
                  waitingRoom: waitingRoom,
                );
                setDState(() => created = link);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: c.accent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Generate Link'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCallSettingsDialog(BuildContext context) async {
    final CalyxColors c = context.calyx;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AnimatedBuilder(
        animation: widget.store,
        builder: (BuildContext _, Widget? __) => AlertDialog(
          backgroundColor: c.surface,
          title: Text('Call Settings', style: TextStyle(color: c.textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Silence Unknown Callers',
                  style: TextStyle(color: c.textPrimary),
                ),
                value: widget.store.silenceUnknownCallers,
                onChanged: (_) => widget.store.toggleSilenceUnknownCallers(),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Protect IP Address in Calls',
                  style: TextStyle(color: c.textPrimary),
                ),
                value: widget.store.protectCallIp,
                onChanged: (_) => widget.store.toggleProtectCallIp(),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCallInfoSheet(BuildContext context, CallRecord rec) async {
    final CalyxColors c = context.calyx;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: CalyxAvatar(contact: rec.contact, radius: 22),
              title: Text(
                rec.contact.name,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${rec.timeLabel} · ${rec.durationLabel}',
                style: TextStyle(color: c.textSecondary),
              ),
            ),
            const Divider(),
            ListTile(
              leading: Icon(Icons.call_rounded, color: c.accent),
              title: Text('Voice Call', style: TextStyle(color: c.textPrimary)),
              onTap: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CallScreen(
                      contact: rec.contact,
                      store: widget.store,
                      initialMode: CallMode.voice,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.videocam_rounded, color: c.accent),
              title: Text('Video Call', style: TextStyle(color: c.textPrimary)),
              onTap: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CallScreen(
                      contact: rec.contact,
                      store: widget.store,
                      initialMode: CallMode.video,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: Icon(Icons.chat_bubble_outline, color: c.textPrimary),
              title: Text('Message', style: TextStyle(color: c.textPrimary)),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.store.selectContactById(rec.contact.id);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
              ),
              title: const Text(
                'Delete Entry',
                style: TextStyle(color: Colors.redAccent),
              ),
              onTap: () {
                widget.store.deleteCallRecord(rec.id);
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CallShortcutChip extends StatelessWidget {
  const _CallShortcutChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 16, color: c.accent),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallQuickCard extends StatelessWidget {
  const _CallQuickCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: highlighted ? c.accent : c.surface,
          borderRadius: BorderRadius.circular(13),
          border: highlighted ? null : Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: highlighted
                        ? Colors.white.withValues(alpha: 0.2)
                        : c.accentSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    color: highlighted ? Colors.white : c.accent,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: highlighted ? Colors.white : c.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: highlighted
                    ? Colors.white.withValues(alpha: 0.85)
                    : c.textSecondary,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SharedFilesScreen extends StatelessWidget {
  const SharedFilesScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final List<({Conversation conv, ChatMessage msg})> convMedia =
        <({Conversation conv, ChatMessage msg})>[];
    for (final Conversation conv in store.conversations) {
      for (final ChatMessage msg in conv.messages) {
        if (msg.type == MessageType.image ||
            msg.type == MessageType.video ||
            msg.type == MessageType.file ||
            msg.type == MessageType.voiceNote) {
          convMedia.add((conv: conv, msg: msg));
        }
      }
    }
    final List<({Conversation conv, ChatMessage msg})> orderedConvMedia =
        convMedia.reversed.toList();
    final int totalCount = orderedConvMedia.isNotEmpty
        ? orderedConvMedia.length
        : store.sharedMedia.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Shared Files & Media ($totalCount)',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              const EncryptedBanner(text: 'Encrypted Vault'),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: totalCount == 0
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.folder_open_rounded,
                          size: 48,
                          color: c.textMuted,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No shared files or media yet.',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    itemCount: totalCount,
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 260,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          childAspectRatio: 0.92,
                        ),
                    itemBuilder: (BuildContext context, int i) {
                      if (orderedConvMedia.isNotEmpty) {
                        final item = orderedConvMedia[i];
                        final ChatMessage msg = item.msg;
                        final String title =
                            msg.fileName ??
                            (msg.type == MessageType.voiceNote
                                ? 'Voice Note (${msg.voiceDuration ?? '0:05'})'
                                : (msg.type == MessageType.video
                                      ? 'Video clip'
                                      : (msg.type == MessageType.image
                                            ? 'Photo'
                                            : 'Document')));
                        final String sub =
                            '${item.conv.contact.name} · ${msg.fileSize ?? msg.timestamp}';
                        return Container(
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.cardBorder),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child:
                                    msg.type == MessageType.image &&
                                        msg.fileUrl != null &&
                                        !msg.isViewOnce
                                    ? Image.network(
                                        msg.fileUrl!,
                                        width: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Icon(
                                            Icons.image_rounded,
                                            size: 40,
                                            color: c.accent,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        width: double.infinity,
                                        color: c.surfaceElevated,
                                        child: Center(
                                          child: Icon(
                                            msg.type == MessageType.video
                                                ? Icons.videocam_rounded
                                                : (msg.type ==
                                                          MessageType.voiceNote
                                                      ? Icons.audiotrack_rounded
                                                      : (msg.type ==
                                                                MessageType
                                                                    .image
                                                            ? Icons
                                                                  .looks_one_rounded
                                                            : Icons
                                                                  .description_rounded)),
                                            size: 42,
                                            color: c.accent,
                                          ),
                                        ),
                                      ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      sub,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final SharedMediaItem item = store.sharedMedia[i];
                      return Container(
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: c.cardBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Image.asset(
                                item.assetPath,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.sizeLabel} · ${item.dateLabel}',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

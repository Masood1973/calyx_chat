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
  bool _showSearch = false;
  int _topTab = 0; // 0: Room, 1: Explore, 2: Channels, 3: Groups
  String _roomCategory = 'Trending';
  String _exploreCategory = 'Party';
  String? _openChannelId;
  final TextEditingController _channelMsgController = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.store.refreshVoiceLounges();
    widget.store.refreshServerGroups();
  }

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

    if (_openChannelId != null && widget.store.channels.isNotEmpty) {
      final CommunityChannel active = widget.store.channels.firstWhere(
        (CommunityChannel ch) => ch.id == _openChannelId,
        orElse: () => widget.store.channels.first,
      );
      return _buildChannelThread(context, active);
    }

    return calyxFloatingTextLayer(
      context,
      Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _topTabBtn(c, 0, 'Room'),
                      _topTabBtn(c, 1, 'Explore'),
                      _topTabBtn(c, 2, 'Channels'),
                      _topTabBtn(c, 3, 'Groups'),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => _showSearch = !_showSearch),
                icon: Icon(
                  Icons.search_rounded,
                  color: c.textPrimary,
                  size: 21,
                ),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(6),
                tooltip: 'Search',
              ),
              IconButton(
                onPressed: () {
                  if (_topTab == 2) {
                    _showCreateChannelDialog(context);
                  } else if (_topTab == 3) {
                    _showCreateGroupDialog(context);
                  } else {
                    _showCreateRoomDialog(context);
                  }
                },
                icon: Icon(
                  Icons.add_circle_outline_rounded,
                  color: c.accent,
                  size: 22,
                ),
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(6),
                tooltip: 'Create New',
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => widget.store.setSection(AppSection.profile),
                borderRadius: BorderRadius.circular(18),
                child: CalyxCircleImage(
                  path: widget.store.currentUserAvatarUrl,
                  size: 30,
                ),
              ),
            ],
          ),
        ),
        if (_showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (String v) => setState(() => _query = v),
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 14,
                shadows: context.floatingShadows,
              ),
              decoration: calyxTransparentSearchDecoration(
                context,
                hintText: 'Search rooms, channels, or public groups...',
                isDense: true,
              ),
            ),
          ),
        Expanded(
          child: switch (_topTab) {
            0 => _buildRoomTab(context, c),
            1 => _buildExploreTab(context, c),
            2 => _buildChannelsTab(context, c, channels),
            _ => _buildGroupsTab(context, c),
          },
        ),
      ],
    ),
    );
  }

  Widget _topTabBtn(CalyxColors c, int idx, String label) {
    final bool active = _topTab == idx;
    return InkWell(
      onTap: () => setState(() => _topTab = idx),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                color: active ? c.textPrimary : c.textSecondary,
                fontSize: active ? 17 : 15,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: active ? 20 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: c.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomTab(BuildContext context, CalyxColors c) {
    final List<VoiceLounge> allLounges = widget.store.voiceLounges;
    final String q = _query.trim().toLowerCase();
    final List<VoiceLounge> filtered = allLounges.where((VoiceLounge r) {
      final bool matchesQuery =
          q.isEmpty ||
          r.title.toLowerCase().contains(q) ||
          r.hostName.toLowerCase().contains(q);
      if (!matchesQuery) return false;
      if (_roomCategory == 'Trending' || _roomCategory == 'Nearby') return true;
      return r.category.toLowerCase() == _roomCategory.toLowerCase();
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'My Room',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _showCreateRoomDialog(context),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Create Room'),
            ),
          ],
        ),
        SizedBox(
          height: 118,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: <Widget>[
              InkWell(
                onTap: () => _showCreateRoomDialog(context),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 96,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: c.accent,
                        child: const Icon(
                          Icons.add_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'New Room',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ...allLounges.map((VoiceLounge r) {
                return InkWell(
                  onTap: () async {
                    await widget.store.joinVoiceLoungeRoom(r.id);
                    if (context.mounted) {
                      openVoiceLoungeScreen(context, widget.store);
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 100,
                    margin: const EdgeInsets.only(right: 10),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Stack(
                          children: <Widget>[
                            CalyxCircleImage(
                              path: r.speakers.isNotEmpty
                                  ? r.speakers.first.avatarAsset
                                  : widget.store.currentUserAvatarUrl,
                              size: 46,
                            ),
                            if (r.isJoined)
                              Positioned(
                                right: 0,
                                top: 0,
                                child: InkWell(
                                  onTap: () =>
                                      widget.store.leaveVoiceLoungeRoom(r.id),
                                  child: const CircleAvatar(
                                    radius: 9,
                                    backgroundColor: Colors.black54,
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '🔊 ${r.listenerCount}',
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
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
        const SizedBox(height: 12),
        Text(
          'Recommended Room',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <String>[
              'Trending',
              'Nearby',
              'Ludo',
              'Talent Show',
              'Friend-Making',
            ].map((String cat) {
              final bool sel = _roomCategory == cat;
              final String label = switch (cat) {
                'Trending' => '🔥 Trending',
                'Nearby' => '📍 Nearby',
                'Ludo' => '🎲 Ludo',
                'Talent Show' => '🎤 Talent Show',
                _ => '🤝 Friend-Making',
              };
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: InkWell(
                  onTap: () => setState(() => _roomCategory = cat),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          label,
                          style: TextStyle(
                            color: sel ? c.accent : c.textSecondary,
                            fontSize: 13,
                            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                        if (sel)
                          Container(
                            margin: const EdgeInsets.only(top: 2),
                            width: 16,
                            height: 2,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        if (_roomCategory == 'Ludo') ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <String>['🎲 Ludo', '🔴 Carrom', '🃏 Jackaroo'].map((
              String g,
            ) {
              return Expanded(
                child: InkWell(
                  onTap: () => openVoiceLoungeScreen(context, widget.store),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: <Widget>[
                        Text(
                          g.split(' ').first,
                          style: const TextStyle(fontSize: 22),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          g.split(' ').last,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'No rooms in $_roomCategory yet. Tap + to create one!',
                style: TextStyle(color: c.textSecondary),
              ),
            ),
          )
        else
          ...filtered.map((VoiceLounge r) => _buildRoomListCard(context, c, r)),
      ],
    );
  }

  Widget _buildRoomListCard(
    BuildContext context,
    CalyxColors c,
    VoiceLounge r,
  ) {
    final String myId = widget.store.currentUser?.id ?? '';
    final bool canManage =
        r.hostId.isEmpty || r.hostId == myId || r.id != 'lounge_main';
    return Card(
      color: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await widget.store.joinVoiceLoungeRoom(r.id);
          if (context.mounted) {
            openVoiceLoungeScreen(context, widget.store);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CalyxCircleImage(
                    path: r.speakers.isNotEmpty
                        ? r.speakers.first.avatarAsset
                        : widget.store.currentUserAvatarUrl,
                    size: 38,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          r.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${r.hostName} · ${r.category}',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '👥 ${r.listenerCount}',
                      style: TextStyle(
                        color: c.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (canManage)
                    PopupMenuButton<String>(
                      onSelected: (String val) {
                        if (val == 'edit') {
                          _showEditRoomDialog(context, r);
                        } else if (val == 'delete') {
                          _confirmDeleteRoom(context, r);
                        }
                      },
                      itemBuilder: (_) => <PopupMenuEntry<String>>[
                        const PopupMenuItem<String>(
                          value: 'edit',
                          child: Text('Edit Room'),
                        ),
                        if (r.id != 'lounge_main')
                          const PopupMenuItem<String>(
                            value: 'delete',
                            child: Text(
                              'Delete Room',
                              style: TextStyle(color: Colors.redAccent),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      r.category,
                      style: const TextStyle(
                        color: Colors.purpleAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r.notice,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 12),
                    ),
                  ),
                ],
              ),
              if (r.speakers.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  children: r.speakers
                      .take(5)
                      .map(
                        (Contact sp) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: CalyxCircleImage(
                            path: sp.avatarAsset,
                            size: 28,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExploreTab(BuildContext context, CalyxColors c) {
    final List<VoiceLounge> rooms = widget.store.voiceLounges;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
      children: <Widget>[
        Text(
          'Ranking',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                height: 110,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFFF59E0B), Color(0xFFD97706)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Popular Rooms',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      rooms.isNotEmpty ? rooms.first.title : 'Voice Lounge',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                children: <Widget>[
                  Container(
                    height: 51,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[Color(0xFF0EA5E9), Color(0xFF2563EB)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Top Gifters · 💎 ${widget.store.loungeDiamonds}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 51,
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[Color(0xFF8B5CF6), Color(0xFF6D28D9)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Popular Users · ${widget.store.contacts.length} online',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Recommended Room',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <String>['Party', 'Couple', 'Music', 'Topics'].map((
              String cat,
            ) {
              final bool sel = _exploreCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: InkWell(
                  onTap: () => setState(() => _exploreCategory = cat),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          cat,
                          style: TextStyle(
                            color: sel ? c.accent : c.textSecondary,
                            fontSize: 13,
                            fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                        if (sel)
                          Container(
                            margin: const EdgeInsets.only(top: 2),
                            width: 16,
                            height: 2,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rooms.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.05,
          ),
          itemBuilder: (BuildContext _, int i) {
            final VoiceLounge r = rooms[i];
            return InkWell(
              onTap: () async {
                await widget.store.joinVoiceLoungeRoom(r.id);
                if (context.mounted) {
                  openVoiceLoungeScreen(context, widget.store);
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        CalyxCircleImage(
                          path: r.speakers.isNotEmpty
                              ? r.speakers.first.avatarAsset
                              : widget.store.currentUserAvatarUrl,
                          size: 42,
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '🔊 ${r.listenerCount}',
                            style: TextStyle(
                              color: c.accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      r.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.category,
                      style: TextStyle(color: c.accent, fontSize: 11),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildChannelsTab(
    BuildContext context,
    CalyxColors c,
    List<CommunityChannel> channels,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'CHANNELS (${channels.length})',
              style: TextStyle(
                color: c.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => _showCreateChannelDialog(context),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add Channel'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (channels.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No channels yet. Tap "Add Channel" to create one!',
                style: TextStyle(color: c.textSecondary),
              ),
            ),
          )
        else
          ...channels.map(
            (CommunityChannel ch) => _ChannelTile(
              channel: ch,
              onTap: () => setState(() => _openChannelId = ch.id),
              onEdit: () => _showRenameChannelDialog(context, ch),
              onDelete: () => _confirmDeleteChannel(context, ch),
            ),
          ),
      ],
    );
  }

  Widget _buildGroupsTab(BuildContext context, CalyxColors c) {
    final List<ServerGroupInfo> allGroups = widget.store.serverGroups;
    final String myId = widget.store.currentUser?.id ?? '';
    final String q = _query.trim().toLowerCase();
    final List<ServerGroupInfo> filtered = allGroups.where((ServerGroupInfo g) {
      if (q.isEmpty) return true;
      return g.name.toLowerCase().contains(q) ||
          g.description.toLowerCase().contains(q);
    }).toList();
    final List<ServerGroupInfo> publicList =
        filtered.where((ServerGroupInfo g) => g.isPublic).toList();
    final List<ServerGroupInfo> privateList =
        filtered.where((ServerGroupInfo g) => !g.isPublic).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 22),
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'GROUPS (PUBLIC & PRIVATE)',
              style: TextStyle(
                color: c.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => _showCreateGroupDialog(context),
              icon: const Icon(Icons.group_add_rounded, size: 16),
              label: const Text('New Group'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Public Groups (${publicList.length})',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        if (publicList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No public groups yet. Create a Public Group so everyone can see & join!',
              style: TextStyle(color: c.textSecondary, fontSize: 12.5),
            ),
          )
        else
          ...publicList.map((ServerGroupInfo g) => _buildGroupCard(c, g, myId)),
        const SizedBox(height: 14),
        Text(
          'My Private Groups (${privateList.length})',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        if (privateList.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No private groups yet.',
              style: TextStyle(color: c.textSecondary, fontSize: 12.5),
            ),
          )
        else
          ...privateList.map((ServerGroupInfo g) => _buildGroupCard(c, g, myId)),
      ],
    );
  }

  Widget _buildGroupCard(CalyxColors c, ServerGroupInfo g, String myId) {
    final bool joined = g.memberIds.contains(myId);
    final bool isCreator = g.creatorId == myId || g.creatorId.isEmpty;
    return Card(
      color: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.transparent,
          child: Icon(
            g.isPublic ? Icons.public_rounded : Icons.lock_rounded,
            color: c.accent,
          ),
        ),
        title: Row(
          children: <Widget>[
            Flexible(
              child: Text(
                g.name,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: g.isPublic
                    ? Colors.green.withValues(alpha: 0.16)
                    : Colors.orange.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                g.isPublic ? 'Public' : 'Private',
                style: TextStyle(
                  color: g.isPublic ? Colors.greenAccent : Colors.orangeAccent,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        subtitle: Text(
          '${g.memberCount} members${g.description.isNotEmpty ? ' · ${g.description}' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: c.textSecondary, fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (g.isPublic)
              FilledButton(
                onPressed: () =>
                    widget.store.joinOrLeaveServerGroup(g.id, !joined),
                style: FilledButton.styleFrom(
                  backgroundColor: joined ? Colors.redAccent : c.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(60, 32),
                ),
                child: Text(joined ? 'Leave' : 'Join'),
              ),
            if (isCreator)
              PopupMenuButton<String>(
                onSelected: (String val) {
                  if (val == 'edit') {
                    _showEditGroupDialog(context, g);
                  } else if (val == 'delete') {
                    _confirmDeleteGroup(context, g);
                  }
                },
                itemBuilder: (_) => const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'edit', child: Text('Edit Group')),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text(
                      'Delete Group',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCreateRoomDialog(BuildContext context) async {
    final TextEditingController titleCtrl = TextEditingController();
    final TextEditingController noticeCtrl = TextEditingController();
    String category = 'Trending';
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Create Voice Room'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Room Title'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const <String>[
                  'Trending',
                  'Nearby',
                  'Ludo',
                  'Talent Show',
                  'Friend-Making',
                  'Party',
                  'Couple',
                  'Music',
                  'Topics',
                ]
                    .map(
                      (String e) =>
                          DropdownMenuItem<String>(value: e, child: Text(e)),
                    )
                    .toList(),
                onChanged: (String? v) =>
                    setLocal(() => category = v ?? 'Trending'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noticeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Welcome Notice (optional)',
                ),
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
                final String t = titleCtrl.text.trim();
                if (t.isEmpty) return;
                Navigator.pop(ctx);
                final VoiceLounge? created =
                    await widget.store.createVoiceLoungeRoom(
                  title: t,
                  category: category,
                  notice: noticeCtrl.text.trim(),
                );
                if (created != null && context.mounted) {
                  openVoiceLoungeScreen(context, widget.store);
                }
              },
              child: const Text('Create & Open'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    noticeCtrl.dispose();
  }

  Future<void> _showEditRoomDialog(
    BuildContext context,
    VoiceLounge r,
  ) async {
    final TextEditingController titleCtrl =
        TextEditingController(text: r.title);
    final TextEditingController noticeCtrl =
        TextEditingController(text: r.notice);
    String category = r.category;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Edit Voice Room'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Room Title'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const <String>[
                  'Trending',
                  'Nearby',
                  'Ludo',
                  'Talent Show',
                  'Friend-Making',
                  'Party',
                  'Couple',
                  'Music',
                  'Topics',
                ]
                    .map(
                      (String e) =>
                          DropdownMenuItem<String>(value: e, child: Text(e)),
                    )
                    .toList(),
                onChanged: (String? v) =>
                    setLocal(() => category = v ?? r.category),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noticeCtrl,
                decoration: const InputDecoration(labelText: 'Welcome Notice'),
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
                Navigator.pop(ctx);
                await widget.store.updateVoiceLoungeRoom(
                  r.id,
                  title: titleCtrl.text.trim(),
                  category: category,
                  notice: noticeCtrl.text.trim(),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    noticeCtrl.dispose();
  }

  Future<void> _confirmDeleteRoom(BuildContext context, VoiceLounge r) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete Voice Room?'),
        content: Text('Delete "${r.title}" permanently?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              await widget.store.deleteVoiceLoungeRoom(r.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteChannel(
    BuildContext context,
    CommunityChannel ch,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete Channel?'),
        content: Text('Delete "#${ch.slug}" permanently?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              await widget.store.deleteChannel(ch.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateGroupDialog(BuildContext context) async {
    final TextEditingController nameCtrl = TextEditingController();
    final TextEditingController descCtrl = TextEditingController();
    bool isPublic = true;
    final Set<String> selectedMemberIds = <String>{};
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('New Group'),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('🌐 Public'),
                          selected: isPublic,
                          onSelected: (_) => setLocal(() => isPublic = true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('🔒 Private'),
                          selected: !isPublic,
                          onSelected: (_) => setLocal(() => isPublic = false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Group Name'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                    ),
                  ),
                  if (!isPublic && widget.store.contacts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Add Friends:',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    ...widget.store.contacts
                        .where((Contact ct) => !ct.isGroup)
                        .take(8)
                        .map((Contact ct) {
                      final bool checked = selectedMemberIds.contains(ct.id);
                      return CheckboxListTile(
                        dense: true,
                        title: Text(ct.name),
                        value: checked,
                        onChanged: (bool? v) {
                          setLocal(() {
                            if (v == true) {
                              selectedMemberIds.add(ct.id);
                            } else {
                              selectedMemberIds.remove(ct.id);
                            }
                          });
                        },
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final String n = nameCtrl.text.trim();
                if (n.isEmpty) return;
                Navigator.pop(ctx);
                final List<Contact> members = widget.store.contacts
                    .where((Contact c) => selectedMemberIds.contains(c.id))
                    .toList();
                await widget.store.createServerGroup(
                  name: n,
                  description: descCtrl.text.trim(),
                  isPublic: isPublic,
                  members: members,
                );
              },
              child: const Text('Create Group'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _showEditGroupDialog(
    BuildContext context,
    ServerGroupInfo g,
  ) async {
    final TextEditingController nameCtrl = TextEditingController(text: g.name);
    final TextEditingController descCtrl =
        TextEditingController(text: g.description);
    bool isPublic = g.isPublic;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) setLocal) =>
            AlertDialog(
          title: const Text('Edit Group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('🌐 Public'),
                      selected: isPublic,
                      onSelected: (_) => setLocal(() => isPublic = true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('🔒 Private'),
                      selected: !isPublic,
                      onSelected: (_) => setLocal(() => isPublic = false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Group Name'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Description'),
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
                Navigator.pop(ctx);
                await widget.store.updateServerGroup(
                  g.id,
                  name: nameCtrl.text.trim(),
                  description: descCtrl.text.trim(),
                  isPublic: isPublic,
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _confirmDeleteGroup(
    BuildContext context,
    ServerGroupInfo g,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Delete Group?'),
        content: Text('Delete "${g.name}" permanently?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              await widget.store.deleteServerGroup(g.id);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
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
  const _ChannelTile({
    required this.channel,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  final CommunityChannel channel;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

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
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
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
                  if (onEdit != null || onDelete != null)
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      iconSize: 18,
                      onSelected: (String v) {
                        if (v == 'edit') onEdit?.call();
                        if (v == 'delete') onDelete?.call();
                      },
                      itemBuilder: (_) => <PopupMenuEntry<String>>[
                        if (onEdit != null)
                          const PopupMenuItem<String>(
                            value: 'edit',
                            child: Text('Edit Channel'),
                          ),
                        if (onDelete != null)
                          const PopupMenuItem<String>(
                            value: 'delete',
                            child: Text(
                              'Delete Channel',
                              style: TextStyle(color: Colors.redAccent),
                            ),
                          ),
                      ],
                    ),
                  if (channel.hasUnread) ...<Widget>[
                    const SizedBox(height: 8),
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

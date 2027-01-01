import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../utils/media_actions.dart';
import '../widgets/calyx_widgets.dart';
import 'call_screen.dart';
import 'calls_and_files_screens.dart';
import 'calyx_live_hub_screen.dart';
import 'channels_screen.dart';
import 'chat_detail_screen.dart';
import 'contact_info_screen.dart';
import 'live_room_screen.dart';
import 'settings_screen.dart';

void showInstallCalyxAppsSheet(BuildContext context) {
  final CalyxColors c = context.calyx;
  final bool onLiveRoute = kIsWeb && Uri.base.path.startsWith('/live');
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Install 2 Calyx Apps',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Install CalyxChat aur Calyx Live dono alag-alag apps ki tarah apni home screen par add karein.',
                style: TextStyle(color: c.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: c.accent.withValues(alpha: 0.18),
                      child: Icon(Icons.chat_bubble_rounded, color: c.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '1. CalyxChat',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            'Private Chats, Calls & Channels',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (onLiveRoute) {
                          await openUrlInNewTab('https://calyxchat-app.cloud.run/');
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          return;
                        }
                        final bool triggered = await triggerPwaInstallPrompt();
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (!triggered && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Browser menu (⋮ / Share) se "Add to Home screen / Install app" select karein.',
                              ),
                            ),
                          );
                        }
                      },
                      style: FilledButton.styleFrom(backgroundColor: c.accent),
                      child: const Text('Install'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.65),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: const Color(0xFF0A2E24),
                      child: const Icon(
                        Icons.podcasts_rounded,
                        color: Color(0xFFD4AF37),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '2. Calyx Live',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            'Live Rooms, Short Videos, PK & Gifts',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (onLiveRoute) {
                          final bool triggered = await triggerPwaInstallPrompt();
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          if (!triggered && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Browser menu (⋮ / Share) se "Add to Home screen / Install app" select karein.',
                                ),
                              ),
                            );
                          }
                          return;
                        }
                        await openUrlInNewTab('https://calyxchat-app.cloud.run/live/');
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Calyx Live tab open ho gaya — browser menu se "Install Calyx Live" karein!',
                              ),
                            ),
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: Colors.black,
                      ),
                      child: const Text('Install'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.store});

  final CalyxStore store;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _openedLiveRoute = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && Uri.base.path.startsWith('/live') && !_openedLiveRoute) {
      _openedLiveRoute = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          openCalyxLiveHub(context, widget.store);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double w = constraints.maxWidth;
        if (w >= 1120) {
          return _DesktopThreePaneShell(store: widget.store);
        }
        if (w >= 720) {
          return _TabletTwoPaneShell(store: widget.store);
        }
        return _MobileShell(store: widget.store);
      },
    );
  }
}

class IncomingCallBanner extends StatelessWidget {
  const IncomingCallBanner({
    super.key,
    required this.incoming,
    required this.onDecline,
    required this.onAccept,
  });

  final IncomingCall incoming;
  final VoidCallback onDecline;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: c.accent.withValues(alpha: 0.6),
            width: 1.5,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Colors.black45,
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            CalyxAvatar(contact: incoming.caller, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    incoming.caller.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    incoming.isTransfer
                        ? (incoming.isVideo
                              ? 'Transfer Active Video Call...'
                              : 'Transfer Active Voice Call...')
                        : (incoming.isVideo
                              ? 'Incoming HD Video Call...'
                              : 'Incoming HD Voice Call...'),
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton.filled(
              onPressed: onDecline,
              style: IconButton.styleFrom(backgroundColor: c.danger),
              icon: const Icon(Icons.call_end_rounded, color: Colors.white),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: onAccept,
              style: IconButton.styleFrom(backgroundColor: c.accent),
              icon: Icon(
                incoming.isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mobile layout (< 720px) with swipeable pages and a synchronized
/// horizontally scrollable bottom tab bar (4 visible slots across 5 tabs).
class _MobileShell extends StatefulWidget {
  const _MobileShell({required this.store});

  final CalyxStore store;

  @override
  State<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<_MobileShell> {
  late final PageController _pageController;
  late final ScrollController _navScrollController;
  late final ValueNotifier<int> _navIndexNotifier;
  int _lastSectionIndex = 0;
  bool _programmaticScroll = false;

  int _sectionToIndex(AppSection section) {
    return switch (section) {
      AppSection.home => 0,
      AppSection.chats || AppSection.files => 1,
      AppSection.calls => 2,
      AppSection.channels => 3,
      AppSection.settings => 4,
      AppSection.profile => 5,
    };
  }

  AppSection _indexToSection(int idx) {
    return switch (idx) {
      0 => AppSection.home,
      1 => AppSection.chats,
      2 => AppSection.calls,
      3 => AppSection.channels,
      4 => AppSection.settings,
      _ => AppSection.profile,
    };
  }

  @override
  void initState() {
    super.initState();
    _lastSectionIndex = _sectionToIndex(widget.store.activeSection);
    _navIndexNotifier = ValueNotifier<int>(_lastSectionIndex);
    _pageController = PageController(initialPage: _lastSectionIndex);
    _navScrollController = ScrollController();
    _pageController.addListener(_syncNavScrollWithPage);
    widget.store.addListener(_handleStoreChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncNavScrollWithPage();
    });
  }

  @override
  void dispose() {
    widget.store.removeListener(_handleStoreChange);
    _pageController.removeListener(_syncNavScrollWithPage);
    _pageController.dispose();
    _navScrollController.dispose();
    _navIndexNotifier.dispose();
    super.dispose();
  }

  void _syncNavScrollWithPage() {
    if (!mounted || !_navScrollController.hasClients) return;
    final double maxScroll = _navScrollController.position.maxScrollExtent;
    if (maxScroll <= 0) return;
    final double page = _pageController.hasClients
        ? (_pageController.page ?? _lastSectionIndex.toDouble())
        : _lastSectionIndex.toDouble();
    // Glide 1:1 with finger between Home (0) -> Chats (1) -> Calls (2),
    // and stay completely still on Calls (2) -> Channels (3) -> Settings (4) -> Profile (5).
    final double targetOffset = (page.clamp(0.0, 2.0) / 2.0) * maxScroll;
    if ((_navScrollController.offset - targetOffset).abs() > 0.5) {
      _navScrollController.jumpTo(targetOffset.clamp(0.0, maxScroll));
    }
  }

  void _handleStoreChange() {
    if (!mounted) return;
    final int target = _sectionToIndex(widget.store.activeSection);
    if (target != _lastSectionIndex && _pageController.hasClients) {
      _lastSectionIndex = target;
      _navIndexNotifier.value = target;
      _programmaticScroll = true;
      _pageController
          .animateToPage(
            target,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            _programmaticScroll = false;
          });
    }
  }

  void _selectTab(int idx) {
    _lastSectionIndex = idx;
    _navIndexNotifier.value = idx;
    widget.store.setSection(_indexToSection(idx));
    if (_pageController.hasClients) {
      _programmaticScroll = true;
      _pageController
          .animateToPage(
            idx,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            _programmaticScroll = false;
          });
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;

    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            AnimatedBuilder(
              animation: widget.store,
              builder: (BuildContext context, _) =>
                  LiveMiniBar(store: widget.store),
            ),
            Expanded(
              child: NotificationListener<ScrollEndNotification>(
                onNotification: (ScrollEndNotification notification) {
                  if (notification.depth == 0 && !_programmaticScroll) {
                    final int settledIdx =
                        (_pageController.page ?? _lastSectionIndex.toDouble())
                            .round()
                            .clamp(0, 5);
                    if (_lastSectionIndex != settledIdx) {
                      _lastSectionIndex = settledIdx;
                      _navIndexNotifier.value = settledIdx;
                    }
                    final AppSection settled = _indexToSection(settledIdx);
                    if (widget.store.activeSection != settled) {
                      widget.store.setSection(settled);
                    }
                  }
                  return false;
                },
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: const <PointerDeviceKind>{
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                      PointerDeviceKind.stylus,
                    },
                    scrollbars: false,
                  ),
                  child: PageView(
                    controller: _pageController,
                    allowImplicitScrolling: true,
                    physics: const _AirPageScrollPhysics(
                      parent: ClampingScrollPhysics(),
                    ),
                    dragStartBehavior: DragStartBehavior.down,
                    children: <Widget>[
                      _KeepAlivePage(child: _HomeTabView(store: widget.store)),
                      _KeepAlivePage(
                        child: _MobileChatsList(store: widget.store),
                      ),
                      _KeepAlivePage(child: CallsScreen(store: widget.store)),
                      _KeepAlivePage(
                        child: ChannelsScreen(store: widget.store),
                      ),
                      _KeepAlivePage(
                        child: SettingsScreen(store: widget.store),
                      ),
                      _KeepAlivePage(child: ProfileScreen(store: widget.store)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: _navIndexNotifier,
        builder: (BuildContext context, int navIndex, _) {
          return Container(
            decoration: BoxDecoration(
              color: c.surface,
              border: Border(top: BorderSide(color: c.cardBorder)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: 66,
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final double itemWidth = constraints.maxWidth / 4;
                    return SingleChildScrollView(
                      controller: _navScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: Row(
                        children: <Widget>[
                          _MobileNavItem(
                            width: itemWidth,
                            label: 'Home',
                            icon: Icons.home_outlined,
                            selectedIcon: Icons.home_rounded,
                            selected: navIndex == 0,
                            onTap: () => _selectTab(0),
                          ),
                          _MobileNavItem(
                            width: itemWidth,
                            label: 'Chats',
                            icon: Icons.chat_bubble_outline_rounded,
                            selectedIcon: Icons.chat_bubble_rounded,
                            selected: navIndex == 1,
                            badgeCount: widget.store.totalUnreadChats,
                            onTap: () => _selectTab(1),
                          ),
                          _MobileNavItem(
                            width: itemWidth,
                            label: 'Calls',
                            icon: Icons.call_outlined,
                            selectedIcon: Icons.call_rounded,
                            selected: navIndex == 2,
                            onTap: () => _selectTab(2),
                          ),
                          _MobileNavItem(
                            width: itemWidth,
                            label: 'Channels',
                            icon: Icons.campaign_outlined,
                            selectedIcon: Icons.campaign_rounded,
                            selected: navIndex == 3,
                            onTap: () => _selectTab(3),
                          ),
                          _MobileNavItem(
                            width: itemWidth,
                            label: 'Settings',
                            icon: Icons.settings_outlined,
                            selectedIcon: Icons.settings_rounded,
                            selected: navIndex == 4,
                            onTap: () => _selectTab(4),
                          ),
                          _MobileNavItem(
                            width: itemWidth,
                            label: 'Profile',
                            icon: Icons.person_outline_rounded,
                            selectedIcon: Icons.person_rounded,
                            selected: navIndex == 5,
                            avatarPath: widget.store.currentUserAvatarUrl,
                            onTap: () => _selectTab(5),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AirPageScrollPhysics extends PageScrollPhysics {
  const _AirPageScrollPhysics({super.parent});

  @override
  _AirPageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _AirPageScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 420.0,
    ratio: 1.15,
  );

  @override
  double? get dragStartDistanceMotionThreshold => 4.0;
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin<_KeepAlivePage> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _MobileNavItem extends StatelessWidget {
  const _MobileNavItem({
    required this.width,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
    this.avatarPath,
  });

  final double width;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;
  final String? avatarPath;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Widget iconWidget = avatarPath != null
        ? Container(
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? c.accent : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: CalyxCircleImage(path: avatarPath!, size: 22),
          )
        : Badge(
            isLabelVisible: badgeCount > 0,
            backgroundColor: c.accent,
            label: Text('$badgeCount'),
            child: Icon(
              selected ? selectedIcon : icon,
              color: selected ? c.accent : c.textSecondary,
              size: 22,
            ),
          );

    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: 66,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? c.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: iconWidget,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? c.accent : c.textSecondary,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _ChatTabFilter { all, unread, groups, pinned }

class _MobileChatsList extends StatefulWidget {
  const _MobileChatsList({required this.store});

  final CalyxStore store;

  @override
  State<_MobileChatsList> createState() => _MobileChatsListState();
}

class _MobileChatsListState extends State<_MobileChatsList> {
  _ChatTabFilter _filter = _ChatTabFilter.all;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final CalyxStore store = widget.store;
    final List<Conversation> allConvs = store.filteredConversations;
    final List<Conversation> convs = switch (_filter) {
      _ChatTabFilter.all => allConvs,
      _ChatTabFilter.unread =>
        allConvs.where((Conversation cv) => cv.unreadCount > 0).toList(),
      _ChatTabFilter.groups =>
        allConvs.where((Conversation cv) => cv.contact.isGroup).toList(),
      _ChatTabFilter.pinned =>
        allConvs
            .where(
              (Conversation cv) =>
                  cv.pinnedMessageId != null || cv.contact.isFavorite,
            )
            .toList(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Top Bar: Logo + Chats + Compose + Avatar
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
          child: Row(
            children: <Widget>[
              const CalyxBrandLogo(iconSize: 30, showWordmark: false),
              const SizedBox(width: 10),
              Text(
                'Chats',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => _showNewContactDialog(context, store),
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
                onTap: () => store.setSection(AppSection.profile),
                borderRadius: BorderRadius.circular(18),
                child: CalyxCircleImage(
                  path: store.currentUserAvatarUrl,
                  size: 32,
                ),
              ),
            ],
          ),
        ),
        // Search bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: TextField(
            onChanged: store.setSearchQuery,
            style: TextStyle(color: c.textPrimary, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search messages, calls, groups...',
              prefixIcon: Icon(
                Icons.search_rounded,
                color: c.textMuted,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        // Filter Chips: All, Unread, Groups, Pinned
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children:
                <_ChatTabFilter>[
                  _ChatTabFilter.all,
                  _ChatTabFilter.unread,
                  _ChatTabFilter.groups,
                  _ChatTabFilter.pinned,
                ].map((_ChatTabFilter f) {
                  final bool selected = _filter == f;
                  final String label = switch (f) {
                    _ChatTabFilter.all => 'All',
                    _ChatTabFilter.unread => 'Unread',
                    _ChatTabFilter.groups => 'Groups',
                    _ChatTabFilter.pinned => 'Pinned',
                  };
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => setState(() => _filter = f),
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
                          label,
                          style: TextStyle(
                            color: selected ? Colors.white : c.textSecondary,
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            'ACTIVE THREADS',
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Conversations list as individual rounded cards
        Expanded(
          child: convs.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 46,
                          color: c.accent.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No chats yet',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap the compose icon at the top to start chatting.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  itemCount: convs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (BuildContext context, int i) {
                    final Conversation conv = convs[i];
                    return Container(
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: _ConversationListRow(
                        conversation: conv,
                        selected: false,
                        onTap: () {
                          store.selectConversation(conv.id);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MobileChatDetailPage(
                                store: store,
                                conversationId: conv.id,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
        // Encryption footer pill
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.accent.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(Icons.lock_outline_rounded, color: c.accent, size: 14),
                const SizedBox(width: 6),
                Text(
                  'All messages are end-to-end encrypted',
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

/// Tablet 2-Pane Split Shell (720px - 1119px)
class _TabletTwoPaneShell extends StatelessWidget {
  const _TabletTwoPaneShell({required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Row(
          children: <Widget>[
            SizedBox(width: 300, child: _LeftDesktopSidebar(store: store)),
            VerticalDivider(width: 1, color: c.cardBorder),
            Expanded(
              child: _CenterMainPane(store: store, showInspectorToggle: false),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desktop & Web 3-Pane Shell (>= 1120px) matching e4fnp0.jpg (Dark) & y98qvy.jpg (Light)
class _DesktopThreePaneShell extends StatelessWidget {
  const _DesktopThreePaneShell({required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Row(
        children: <Widget>[
          SizedBox(width: 276, child: _LeftDesktopSidebar(store: store)),
          VerticalDivider(width: 1, color: c.cardBorder),
          Expanded(
            child: _CenterMainPane(store: store, showInspectorToggle: true),
          ),
          if (store.showRightInspector &&
              store.activeSection == AppSection.chats &&
              store.conversations.isNotEmpty &&
              store.selectedConversationId.isNotEmpty) ...<Widget>[
            VerticalDivider(width: 1, color: c.cardBorder),
            SizedBox(width: 306, child: _RightDesktopInspector(store: store)),
          ],
        ],
      ),
    );
  }
}

class _LeftDesktopSidebar extends StatelessWidget {
  const _LeftDesktopSidebar({required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final List<Conversation> convs = store.filteredConversations;

    return Container(
      color: c.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Brand row + theme toggle + new contact
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 10, 12),
            child: Row(
              children: <Widget>[
                const CalyxBrandLogo(iconSize: 28, fontSize: 19),
                const Spacer(),
                IconButton(
                  onPressed: store.toggleThemeMode,
                  icon: Icon(
                    context.isDark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    size: 19,
                    color: c.textSecondary,
                  ),
                  tooltip: 'Switch Light / Dark theme',
                ),
                IconButton(
                  onPressed: () => _showContactsManagerDialog(context, store),
                  icon: Icon(
                    Icons.contacts_outlined,
                    size: 19,
                    color: c.textSecondary,
                  ),
                  tooltip: 'Contacts & Blocked',
                ),
                IconButton(
                  onPressed: () => _showNewContactDialog(context, store),
                  icon: Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 19,
                    color: c.accent,
                  ),
                  tooltip: 'Add Contact',
                ),
              ],
            ),
          ),
          // Primary Nav: Chats, Calls, Channels 🌱, Files, Settings
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: <Widget>[
                _SidebarNavTile(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  selected: store.activeSection == AppSection.home,
                  onTap: () => store.setSection(AppSection.home),
                ),
                _SidebarNavTile(
                  icon: Icons.chat_bubble_rounded,
                  label: 'Chats',
                  badgeCount: store.totalUnreadChats,
                  selected: store.activeSection == AppSection.chats,
                  onTap: () => store.setSection(AppSection.chats),
                ),
                _SidebarNavTile(
                  icon: Icons.call_rounded,
                  label: 'Calls',
                  selected: store.activeSection == AppSection.calls,
                  onTap: () => store.setSection(AppSection.calls),
                ),
                _SidebarNavTile(
                  icon: Icons.campaign_rounded,
                  label: 'Channels 🌱',
                  selected: store.activeSection == AppSection.channels,
                  onTap: () => store.setSection(AppSection.channels),
                ),
                _SidebarNavTile(
                  icon: Icons.folder_rounded,
                  label: 'Files',
                  selected: store.activeSection == AppSection.files,
                  onTap: () => store.setSection(AppSection.files),
                ),
                _SidebarNavTile(
                  icon: Icons.settings_rounded,
                  label: 'Settings',
                  selected: store.activeSection == AppSection.settings,
                  onTap: () => store.setSection(AppSection.settings),
                ),
                _SidebarNavTile(
                  icon: Icons.person_rounded,
                  label: 'Profile',
                  selected: store.activeSection == AppSection.profile,
                  onTap: () => store.setSection(AppSection.profile),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
              onChanged: store.setSearchQuery,
              style: TextStyle(color: c.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search threads...',
                isDense: true,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 17,
                  color: c.textMuted,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Active Threads',
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: <Widget>[
                ...convs.map((Conversation conv) {
                  final bool selected =
                      store.activeSection == AppSection.chats &&
                      store.selectedConversationId == conv.id;
                  return _ConversationListRow(
                    conversation: conv,
                    selected: selected,
                    compact: true,
                    onTap: () => store.selectConversation(conv.id),
                  );
                }),
                const SizedBox(height: 8),
                Divider(height: 1, color: c.cardBorder),
                const SizedBox(height: 8),
                ...store.channels.take(2).map((CommunityChannel ch) {
                  return InkWell(
                    onTap: () => store.setSection(AppSection.channels),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: <Widget>[
                          Text(
                            '#',
                            style: TextStyle(
                              color: c.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  ch.slug,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  '${ch.lastSender}: ${ch.lastMessage}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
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
        ],
      ),
    );
  }
}

class _CenterMainPane extends StatelessWidget {
  const _CenterMainPane({
    required this.store,
    required this.showInspectorToggle,
  });

  final CalyxStore store;
  final bool showInspectorToggle;

  @override
  Widget build(BuildContext context) {
    switch (store.activeSection) {
      case AppSection.home:
        return _HomeTabView(store: store);
      case AppSection.chats:
        if (store.conversations.isEmpty ||
            store.selectedConversationId.isEmpty) {
          final CalyxColors c = context.calyx;
          final bool noConvs = store.conversations.isEmpty;
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.forum_outlined,
                    size: 52,
                    color: c.accent.withValues(alpha: 0.7),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    noConvs ? 'No conversations yet' : 'Select a conversation',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    noConvs
                        ? 'Start a real encrypted chat with another registered user.'
                        : 'Choose a chat from the sidebar or start a new encrypted conversation.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textSecondary, fontSize: 13.5),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () => _showNewContactDialog(context, store),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: const Text('Start Real Chat'),
                  ),
                ],
              ),
            ),
          );
        }
        return ChatDetailView(
          store: store,
          conversation: store.selectedConversation,
          showBackButton: false,
          showInspectorToggle: showInspectorToggle,
        );
      case AppSection.calls:
        return CallsScreen(store: store);
      case AppSection.channels:
        return ChannelsScreen(store: store);
      case AppSection.files:
        return SharedFilesScreen(store: store);
      case AppSection.settings:
        return SettingsScreen(store: store);
      case AppSection.profile:
        return ProfileScreen(store: store);
    }
  }
}

/// Right Inspector Pane matching Desktop Dark (e4fnp0) & Light (y98qvy) mockups
class _RightDesktopInspector extends StatelessWidget {
  const _RightDesktopInspector({required this.store});

  final CalyxStore store;

  void _launchCall(BuildContext context, Contact activeContact, bool video) {
    store.logCall(
      activeContact,
      isVideo: video,
      isGroup: activeContact.isGroup,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CallScreen(
          contact: activeContact,
          store: store,
          initialMode: activeContact.isGroup
              ? CallMode.groupVideo
              : (video ? CallMode.video : CallMode.voice),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Conversation conv = store.selectedConversation;
    final Contact activeContact = conv.contact;
    final List<ChatMessage> realShared = conv.messages
        .where(
          (ChatMessage m) =>
              m.type == MessageType.image ||
              m.type == MessageType.video ||
              m.type == MessageType.file ||
              m.type == MessageType.voiceNote,
        )
        .toList()
        .reversed
        .toList();

    return Container(
      color: c.sidebar,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          // Header: HD Video Call
          Row(
            children: <Widget>[
              Text(
                'HD Video Call',
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => _launchCall(context, activeContact, true),
                icon: Icon(
                  Icons.open_in_full_rounded,
                  size: 16,
                  color: c.textSecondary,
                ),
                tooltip: 'Start HD Video Call',
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: store.toggleRightInspector,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: c.textSecondary,
                ),
                tooltip: 'Hide panel',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Real HD Call Launcher Card
          Container(
            height: 176,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: c.surfaceElevated,
              border: Border.all(color: c.cardBorder),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CalyxAvatar(
                        contact: activeContact,
                        radius: 32,
                        showRing: true,
                        showOnlineDot: true,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        activeContact.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activeContact.isOnline
                            ? 'Online · Ready for HD Call'
                            : 'Offline · Tap to Call',
                        style: TextStyle(
                          color: activeContact.isOnline
                              ? c.accent
                              : c.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 36),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 10,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      _MiniCallBtn(
                        icon: Icons.call_rounded,
                        bg: c.accent,
                        fg: Colors.white,
                        onTap: () => _launchCall(context, activeContact, false),
                      ),
                      const SizedBox(width: 14),
                      _MiniCallBtn(
                        icon: Icons.videocam_rounded,
                        bg: c.accent,
                        fg: Colors.white,
                        onTap: () => _launchCall(context, activeContact, true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Chat Participants (2)',
            style: TextStyle(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 10),
          _ParticipantRow(
            name: activeContact.name,
            avatar: activeContact.avatarAsset,
            micOn: activeContact.isOnline,
          ),
          const SizedBox(height: 8),
          _ParticipantRow(
            name: store.currentUser?.name ?? 'You',
            avatar: store.currentUserAvatarUrl,
            micOn: !store.isMiniCallMuted,
          ),
          const SizedBox(height: 16),
          const EncryptedShieldCard(),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Text(
                'Shared Files & Media (${realShared.length})',
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => store.setSection(AppSection.files),
                child: Text(
                  'All',
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (realShared.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.cardBorder),
              ),
              child: Text(
                'No shared media or files in this chat yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.textSecondary, fontSize: 12),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: realShared.take(4).length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 1.25,
              ),
              itemBuilder: (BuildContext context, int i) {
                final ChatMessage item = realShared[i];
                if (item.type == MessageType.image && item.fileUrl != null) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(item.fileUrl!, fit: BoxFit.cover),
                  );
                }
                return Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        item.type == MessageType.video
                            ? Icons.videocam_rounded
                            : (item.type == MessageType.voiceNote
                                  ? Icons.mic_rounded
                                  : Icons.description_rounded),
                        color: c.accent,
                        size: 22,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.fileName ?? item.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ContactInfoScreen(store: store, contact: activeContact),
                ),
              );
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: c.textPrimary,
              side: BorderSide(color: c.cardBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 11),
            ),
            icon: Icon(Icons.person_outline_rounded, size: 18, color: c.accent),
            label: const Text(
              'View Contact Info',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? c.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                size: 18,
                color: selected ? c.accent : c.textSecondary,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? c.textPrimary : c.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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

class _ConversationListRow extends StatelessWidget {
  const _ConversationListRow({
    required this.conversation,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final Conversation conversation;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Contact contact = conversation.contact;
    final bool hasLastMine =
        conversation.messages.isNotEmpty && conversation.messages.last.isMe;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(compact ? 12 : 0),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 18,
          vertical: compact ? 9 : 12,
        ),
        decoration: BoxDecoration(
          color: selected ? c.surfaceElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(compact ? 12 : 0),
        ),
        child: Row(
          children: <Widget>[
            CalyxAvatar(
              contact: contact,
              radius: compact ? 20 : 25,
              showOnlineDot: !contact.isGroup,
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
                          contact.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: compact ? 13.5 : 15,
                          ),
                        ),
                      ),
                      if (contact.isVerified) ...<Widget>[
                        const SizedBox(width: 4),
                        Icon(Icons.verified_rounded, color: c.accent, size: 15),
                      ],
                      if (!contact.isGroup) ...<Widget>[
                        const SizedBox(width: 6),
                        Text(
                          contact.isOnline ? 'Online' : 'Offline',
                          style: TextStyle(
                            color: contact.isOnline ? c.accent : c.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    conversation.lastMessagePreview,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: compact ? 12 : 13,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (hasLastMine) ...<Widget>[
                      Icon(Icons.done_all_rounded, size: 14, color: c.accent),
                      const SizedBox(width: 3),
                    ],
                    Text(
                      conversation.lastTime,
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (conversation.unreadCount > 0)
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: c.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${conversation.unreadCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    required this.name,
    required this.avatar,
    required this.micOn,
  });

  final String name;
  final String avatar;
  final bool micOn;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Row(
      children: <Widget>[
        CalyxCircleImage(path: avatar, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Icon(
          micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
          size: 17,
          color: micOn ? c.accent : c.textMuted,
        ),
      ],
    );
  }
}

class _MiniCallBtn extends StatelessWidget {
  const _MiniCallBtn({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Icon(icon, color: fg, size: 17),
      ),
    );
  }
}

Future<void> _showNewContactDialog(
  BuildContext context,
  CalyxStore store,
) async {
  if (store.isAuthenticated) {
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => _UserSearchDialog(store: store),
    );
    return;
  }

  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController handleCtrl = TextEditingController();
  final TextEditingController phoneCtrl = TextEditingController();
  final TextEditingController bioCtrl = TextEditingController();
  final CalyxColors c = context.calyx;

  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      return AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: <Widget>[
            Icon(Icons.person_add_alt_1_rounded, color: c.accent),
            const SizedBox(width: 8),
            Text(
              'New Encrypted Contact',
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
                controller: nameCtrl,
                decoration: const InputDecoration(
                  hintText: 'Full Name (e.g. Maya Lin)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: handleCtrl,
                decoration: const InputDecoration(
                  hintText: 'Handle (e.g. @mayalin)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  hintText: 'Phone (+1 555 ...)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bioCtrl,
                decoration: const InputDecoration(hintText: 'Bio / Role'),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              store.addNewContact(
                name: nameCtrl.text,
                handle: handleCtrl.text.trim().isEmpty
                    ? '@${nameCtrl.text.trim().toLowerCase().replaceAll(' ', '')}'
                    : handleCtrl.text,
                phone: phoneCtrl.text,
                bio: bioCtrl.text,
              );
              Navigator.of(ctx).pop();
            },
            child: const Text('Start Chat'),
          ),
        ],
      );
    },
  );

  nameCtrl.dispose();
  handleCtrl.dispose();
  phoneCtrl.dispose();
  bioCtrl.dispose();
}

class _UserSearchDialog extends StatefulWidget {
  const _UserSearchDialog({required this.store});

  final CalyxStore store;

  @override
  State<_UserSearchDialog> createState() => _UserSearchDialogState();
}

class _UserSearchDialogState extends State<_UserSearchDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<UserAccount> _users = <UserAccount>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUsers('');
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsers(String query) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<UserAccount> results = await widget.store
          .searchRegisteredUsers(query);
      if (!mounted) return;
      setState(() {
        _users = results;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load registered users from server.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return AlertDialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: <Widget>[
          Icon(Icons.person_search_rounded, color: c.accent),
          const SizedBox(width: 8),
          Text(
            'Start Real Chat',
            style: TextStyle(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        height: 320,
        child: Column(
          children: <Widget>[
            TextField(
              controller: _searchCtrl,
              onChanged: _loadUsers,
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search by name, @handle, or email...',
                prefixIcon: Icon(Icons.search_rounded, color: c.textMuted),
              ),
            ),
            if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...<Widget>[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final UserAccount? picked =
                        await showDialog<UserAccount>(
                          context: context,
                          builder: (_) =>
                              _PhoneContactsPickerDialog(store: widget.store),
                        );
                    if (picked != null && context.mounted) {
                      await widget.store.startChatWithUser(picked);
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  icon: Icon(Icons.contacts_rounded, color: c.accent, size: 18),
                  label: Text(
                    'Add from Phone Contacts',
                    style: TextStyle(
                      color: c.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: c.accent.withValues(alpha: 0.6)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Text(
                        _error!,
                        style: TextStyle(color: c.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    )
                  : _users.isEmpty
                  ? Center(
                      child: Text(
                        'No other registered users yet.\nSign up a second account in another browser tab to chat!',
                        style: TextStyle(color: c.textSecondary, fontSize: 13),
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.separated(
                      itemCount: _users.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: c.cardBorder),
                      itemBuilder: (BuildContext context, int i) {
                        final UserAccount u = _users[i];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: c.accentSoft,
                            child: Text(
                              u.name.isNotEmpty ? u.name[0].toUpperCase() : 'C',
                              style: TextStyle(
                                color: c.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Text(
                            u.name,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            '${u.handle} · ${u.email}',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: c.accent,
                            size: 19,
                          ),
                          onTap: () async {
                            await widget.store.startChatWithUser(u);
                            if (mounted) {
                              Navigator.of(context).pop();
                            }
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
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Close', style: TextStyle(color: c.textSecondary)),
        ),
      ],
    );
  }
}

class _PhoneContactEntry {
  const _PhoneContactEntry({
    required this.name,
    required this.phone,
    required this.phones,
    this.calyxUser,
  });

  final String name;
  final String phone;
  final List<String> phones;
  final UserAccount? calyxUser;
}

class _PhoneContactsPickerDialog extends StatefulWidget {
  const _PhoneContactsPickerDialog({required this.store});

  final CalyxStore store;

  @override
  State<_PhoneContactsPickerDialog> createState() =>
      _PhoneContactsPickerDialogState();
}

class _PhoneContactsPickerDialogState
    extends State<_PhoneContactsPickerDialog> {
  static const MethodChannel _mediaChannel = MethodChannel('calyxchat/media');
  final TextEditingController _filterCtrl = TextEditingController();
  List<_PhoneContactEntry> _all = <_PhoneContactEntry>[];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  static String _digitsOnly(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9]'), '');
  }

  static bool _phonesMatch(String a, String b) {
    final String da = _digitsOnly(a);
    final String db = _digitsOnly(b);
    if (da.length < 7 || db.length < 7) return false;
    if (da == db) return true;
    final String tailA = da.length > 8 ? da.substring(da.length - 8) : da;
    final String tailB = db.length > 8 ? db.substring(db.length - 8) : db;
    return tailA == tailB;
  }

  Future<void> _loadContacts() async {
    try {
      final List<dynamic> results = await Future.wait<dynamic>(<Future<dynamic>>[
        _mediaChannel.invokeListMethod<dynamic>('getAllPhoneContacts'),
        widget.store
            .searchRegisteredUsers('')
            .catchError((_) => <UserAccount>[]),
      ]);

      final List<dynamic> rawContacts =
          (results[0] as List<dynamic>?) ?? <dynamic>[];
      final List<UserAccount> calyxUsers =
          (results[1] as List<UserAccount>?) ?? <UserAccount>[];

      final List<_PhoneContactEntry> mapped = <_PhoneContactEntry>[];
      for (final dynamic item in rawContacts) {
        if (item is! Map) continue;
        final String name = (item['name'] as String? ?? '').trim();
        final String primaryPhone = (item['phone'] as String? ?? '').trim();
        final List<String> phones =
            (item['phones'] as List<dynamic>? ?? <dynamic>[])
                .map((e) => '$e')
                .toList();
        if (name.isEmpty || (primaryPhone.isEmpty && phones.isEmpty)) continue;

        UserAccount? match;
        for (final UserAccount u in calyxUsers) {
          final String uPhone = u.phone.isNotEmpty ? u.phone : u.email;
          if (uPhone.isEmpty) continue;
          final bool hit =
              _phonesMatch(primaryPhone, uPhone) ||
              phones.any((String p) => _phonesMatch(p, uPhone));
          if (hit) {
            match = u;
            break;
          }
        }
        mapped.add(
          _PhoneContactEntry(
            name: name,
            phone: primaryPhone.isNotEmpty ? primaryPhone : phones.first,
            phones: phones,
            calyxUser: match,
          ),
        );
      }

      // Show contacts who already use CalyxChat at the top
      mapped.sort((_PhoneContactEntry a, _PhoneContactEntry b) {
        final int ac = a.calyxUser != null ? 0 : 1;
        final int bc = b.calyxUser != null ? 0 : 1;
        if (ac != bc) return ac.compareTo(bc);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      if (!mounted) return;
      setState(() {
        _all = mapped;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load phone contacts: $e';
        _loading = false;
      });
    }
  }

  Future<void> _inviteContact(_PhoneContactEntry entry) async {
    try {
      await _mediaChannel.invokeMethod<bool>(
        'shareText',
        <String, dynamic>{
          'subject': 'Join me on CalyxChat',
          'text':
              'Hi ${entry.name}, join me on CalyxChat for private HD calls and encrypted messaging!',
        },
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final String q = _query.trim().toLowerCase();
    final List<_PhoneContactEntry> filtered = q.isEmpty
        ? _all
        : _all
              .where(
                (_PhoneContactEntry e) =>
                    e.name.toLowerCase().contains(q) ||
                    e.phone.toLowerCase().contains(q) ||
                    (e.calyxUser?.handle.toLowerCase().contains(q) ?? false),
              )
              .toList();

    return AlertDialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: <Widget>[
          Icon(Icons.contacts_rounded, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Phone Contacts',
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        height: 360,
        child: Column(
          children: <Widget>[
            TextField(
              controller: _filterCtrl,
              onChanged: (String v) => setState(() => _query = v),
              style: TextStyle(color: c.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Search phone contacts...',
                prefixIcon: Icon(Icons.search_rounded, color: c.textMuted),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? Center(
                      child: Text(
                        _error!,
                        style: TextStyle(color: c.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    )
                  : filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No matching phone contacts.',
                        style: TextStyle(color: c.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: c.cardBorder),
                      itemBuilder: (BuildContext _, int i) {
                        final _PhoneContactEntry entry = filtered[i];
                        final UserAccount? u = entry.calyxUser;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: u != null
                                ? c.accent.withValues(alpha: 0.18)
                                : c.surfaceElevated,
                            child: Text(
                              entry.name[0].toUpperCase(),
                              style: TextStyle(
                                color: u != null ? c.accent : c.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          title: Row(
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  entry.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              if (u != null) ...<Widget>[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.accent.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Using CalyxChat',
                                    style: TextStyle(
                                      color: c.accent,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            u != null
                                ? '${entry.phone} · ${u.handle}'
                                : entry.phone,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          trailing: u != null
                              ? Icon(
                                  Icons.chat_bubble_rounded,
                                  color: c.accent,
                                  size: 19,
                                )
                              : TextButton(
                                  onPressed: () => _inviteContact(entry),
                                  child: Text(
                                    'Invite',
                                    style: TextStyle(
                                      color: c.accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                          onTap: () {
                            if (u != null) {
                              Navigator.of(context).pop(u);
                            } else {
                              _inviteContact(entry);
                            }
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
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Close', style: TextStyle(color: c.textSecondary)),
        ),
      ],
    );
  }
}

Future<void> _showContactsManagerDialog(
  BuildContext context,
  CalyxStore store,
) async {
  final CalyxColors c = context.calyx;
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AnimatedBuilder(
      animation: store,
      builder: (BuildContext _, Widget? __) {
        final List<Contact> allContacts = store.contacts
            .where((Contact ct) => !ct.isGroup)
            .toList();
        final List<Contact> blockedContacts = allContacts
            .where((Contact ct) => ct.blocked)
            .toList();
        return DefaultTabController(
          length: 2,
          child: AlertDialog(
            backgroundColor: c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Row(
              children: <Widget>[
                Icon(Icons.contacts_rounded, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Contacts',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await _showNewContactDialog(context, store);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                  label: const Text('Add'),
                ),
              ],
            ),
            content: SizedBox(
              width: 400,
              height: 340,
              child: Column(
                children: <Widget>[
                  TabBar(
                    labelColor: c.accent,
                    unselectedLabelColor: c.textSecondary,
                    tabs: <Widget>[
                      Tab(text: 'All (${allContacts.length})'),
                      Tab(text: 'Blocked (${blockedContacts.length})'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: TabBarView(
                      children: <Widget>[
                        _ContactsListPane(
                          contacts: allContacts,
                          emptyText: 'No contacts yet. Tap Add to start.',
                          store: store,
                          onOpenChat: (Contact ct) {
                            store.selectContactById(ct.id);
                            Navigator.of(ctx).pop();
                          },
                        ),
                        _ContactsListPane(
                          contacts: blockedContacts,
                          emptyText: 'No blocked contacts.',
                          store: store,
                          onOpenChat: (Contact ct) {
                            store.selectContactById(ct.id);
                            Navigator.of(ctx).pop();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Close', style: TextStyle(color: c.textSecondary)),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _ContactsListPane extends StatelessWidget {
  const _ContactsListPane({
    required this.contacts,
    required this.emptyText,
    required this.store,
    required this.onOpenChat,
  });

  final List<Contact> contacts;
  final String emptyText;
  final CalyxStore store;
  final void Function(Contact contact) onOpenChat;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    if (contacts.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          style: TextStyle(color: c.textSecondary, fontSize: 13),
        ),
      );
    }
    return ListView.separated(
      itemCount: contacts.length,
      separatorBuilder: (_, __) => Divider(height: 1, color: c.cardBorder),
      itemBuilder: (BuildContext _, int i) {
        final Contact ct = contacts[i];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: CalyxAvatar(contact: ct, radius: 18, showOnlineDot: true),
          title: Text(
            ct.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ct.blocked ? c.textMuted : c.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          subtitle: Text(
            ct.blocked ? '${ct.handle} · Blocked' : ct.handle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ct.blocked ? Colors.redAccent : c.textSecondary,
              fontSize: 12,
            ),
          ),
          onTap: () => onOpenChat(ct),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                onPressed: () => store.toggleBlockContact(ct.id),
                icon: Icon(
                  ct.blocked ? Icons.lock_open_rounded : Icons.block_rounded,
                  size: 18,
                  color: ct.blocked ? c.accent : Colors.orangeAccent,
                ),
                tooltip: ct.blocked ? 'Unblock Contact' : 'Block Contact',
              ),
              IconButton(
                onPressed: () => store.deleteContact(ct.id),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: Colors.redAccent,
                ),
                tooltip: 'Delete Contact',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeTabView extends StatelessWidget {
  const _HomeTabView({required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    final String q = store.searchQuery.trim().toLowerCase();

    final List<Contact> contacts = store.contacts
        .where(
          (Contact ct) =>
              !ct.blocked &&
              !ct.isGroup &&
              (q.isEmpty || ct.name.toLowerCase().contains(q)),
        )
        .toList();
    final List<Conversation> recentConvs = store.conversations
        .where(
          (Conversation conv) =>
              q.isEmpty ||
              conv.contact.name.toLowerCase().contains(q) ||
              conv.lastMessagePreview.toLowerCase().contains(q),
        )
        .take(3)
        .toList();
    final List<CommunityChannel> channels = store.channels
        .where(
          (CommunityChannel ch) =>
              q.isEmpty ||
              ch.slug.toLowerCase().contains(q) ||
              ch.lastMessage.toLowerCase().contains(q),
        )
        .take(1)
        .toList();
    final VoiceLounge lounge = store.voiceLounge;
    final Contact? primaryContact = contacts.firstOrNull;
    final ScheduledCall? nextScheduled = store.scheduledCalls.firstOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
        // Top Bar: Logo + Home + Search / Bell / Avatar
        Row(
          children: <Widget>[
            const CalyxBrandLogo(iconSize: 30, fontSize: 22),
            if (store.isCurrentUserVerified)
              CalyxVerifiedBadge(tier: store.currentVerifiedTier, size: 17),
            const Spacer(),
            InkWell(
              onTap: () => showWalletSheet(context, store),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Text('🪙', style: TextStyle(fontSize: 13)),
                    const SizedBox(width: 4),
                    Text(
                      '${store.currentCoins} · Lv.${store.currentLevel}',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              onPressed: store.toggleThemeMode,
              icon: Icon(
                dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                color: c.textSecondary,
                size: 21,
              ),
              tooltip: 'Toggle theme',
            ),
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                IconButton(
                  onPressed: () => store.setSection(AppSection.calls),
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: c.textPrimary,
                    size: 22,
                  ),
                  tooltip: 'Activity & Calls',
                ),
                if (store.totalUnreadChats > 0)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 4),
            InkWell(
              onTap: () => store.setSection(AppSection.settings),
              borderRadius: BorderRadius.circular(18),
              child: CalyxCircleImage(
                path: store.currentUserAvatarUrl,
                size: 32,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Search bar: Search chats, channels, rooms...
        TextField(
          onChanged: store.setSearchQuery,
          style: TextStyle(color: c.textPrimary, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Search chats, channels, rooms...',
            prefixIcon: Icon(
              Icons.search_rounded,
              color: c.textMuted,
              size: 20,
            ),
          ),
        ),
        const SizedBox(height: 16),
        // ONLINE NOW
        Text(
          'ONLINE NOW',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const ClampingScrollPhysics(),
            itemCount: contacts.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (BuildContext context, int i) {
              if (i == contacts.length) {
                return GestureDetector(
                  onTap: () => _showNewContactDialog(context, store),
                  child: SizedBox(
                    width: 62,
                    child: Column(
                      children: <Widget>[
                        Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: c.cardBorder,
                                  width: 2,
                                ),
                              ),
                              child: CalyxCircleImage(
                                path: store.currentUserAvatarUrl,
                                size: 48,
                              ),
                            ),
                            Positioned(
                              right: -1,
                              bottom: -1,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: c.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: c.canvas, width: 2),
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
                          'You',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final Contact ct = contacts[i];
              return GestureDetector(
                onTap: () async {
                  await store.selectContactById(ct.id);
                  if (context.mounted &&
                      MediaQuery.of(context).size.width < 720 &&
                      store.selectedConversationId.isNotEmpty) {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => MobileChatDetailPage(
                          store: store,
                          conversationId: store.selectedConversationId,
                        ),
                      ),
                    );
                  }
                },
                child: SizedBox(
                  width: 62,
                  child: Column(
                    children: <Widget>[
                      CalyxAvatar(
                        contact: ct,
                        radius: 25,
                        showRing: true,
                        showOnlineDot: true,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        ct.name.split(' ').first,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        ct.isOnline ? 'Online' : 'Offline',
                        style: TextStyle(
                          color: ct.isOnline ? c.accent : c.textMuted,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // 4 Quick Action Buttons Row: New Chat, Voice Call, Video Call, New Room
        Row(
          children: <Widget>[
            Expanded(
              child: _HomeQuickTile(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'New Chat',
                onTap: () => _showNewContactDialog(context, store),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HomeQuickTile(
                icon: Icons.call_outlined,
                label: 'Voice Call',
                onTap: () {
                  if (primaryContact == null) {
                    store.setSection(AppSection.calls);
                    return;
                  }
                  store.logCall(primaryContact, isVideo: false);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CallScreen(
                        contact: primaryContact,
                        store: store,
                        initialMode: CallMode.voice,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HomeQuickTile(
                icon: Icons.videocam_outlined,
                label: 'Video Call',
                onTap: () {
                  if (primaryContact == null) {
                    store.setSection(AppSection.calls);
                    return;
                  }
                  store.logCall(primaryContact, isVideo: true);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CallScreen(
                        contact: primaryContact,
                        store: store,
                        initialMode: CallMode.video,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HomeQuickTile(
                icon: Icons.podcasts_rounded,
                label: 'New Room',
                onTap: () => _showNewRoomDialog(context, store),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // Live Voice Lounge Card
        Container(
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
            border: Border.all(color: c.accent.withValues(alpha: 0.38)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.mic_rounded, color: c.accent, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      lounge.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => store.setSection(AppSection.channels),
                    child: Icon(
                      Icons.open_in_new_rounded,
                      size: 16,
                      color: c.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'HD Spatial Audio · Encrypted',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  if (lounge.speakers.isEmpty)
                    Expanded(
                      child: Text(
                        'Tap Join Room to start talking live',
                        style: TextStyle(color: c.textSecondary, fontSize: 12),
                      ),
                    )
                  else
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: lounge.speakers.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, int idx) {
                            final Contact sp = lounge.speakers[idx];
                            return Column(
                              children: <Widget>[
                                CalyxAvatar(
                                  contact: sp,
                                  radius: 16,
                                  showRing: true,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  sp.name.split(' ').first,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (lounge.isJoined) ...<Widget>[
                            InkWell(
                              onTap: store.toggleLoungeMute,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: store.isLoungeMuted
                                      ? c.danger.withValues(alpha: 0.16)
                                      : c.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: store.isLoungeMuted
                                        ? c.danger.withValues(alpha: 0.5)
                                        : c.cardBorder,
                                  ),
                                ),
                                child: Icon(
                                  store.isLoungeMuted
                                      ? Icons.mic_off_rounded
                                      : Icons.mic_rounded,
                                  size: 16,
                                  color: store.isLoungeMuted
                                      ? c.danger
                                      : c.accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: store.toggleLoungeSpeaker,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: store.isLoungeSpeakerOn
                                      ? c.accentSoft
                                      : c.surfaceElevated,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: store.isLoungeSpeakerOn
                                        ? c.accent.withValues(alpha: 0.45)
                                        : c.cardBorder,
                                  ),
                                ),
                                child: Icon(
                                  store.isLoungeSpeakerOn
                                      ? Icons.volume_up_rounded
                                      : Icons.hearing_rounded,
                                  size: 16,
                                  color: store.isLoungeSpeakerOn
                                      ? c.accent
                                      : c.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          IconButton(
                            tooltip: 'Install CalyxChat & Calyx Live',
                            onPressed: () => showInstallCalyxAppsSheet(context),
                            icon: Icon(
                              Icons.install_mobile_rounded,
                              size: 20,
                              color: c.accent,
                            ),
                            padding: const EdgeInsets.all(6),
                            constraints: const BoxConstraints(),
                          ),
                          const SizedBox(width: 4),
                          ElevatedButton.icon(
                            onPressed: () {
                              if (store.activeLiveRoom != null) {
                                openActiveLiveRoom(context, store);
                              } else {
                                openCalyxLiveHub(context, store);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.podcasts_rounded,
                              size: 16,
                            ),
                            label: Text(
                              store.activeLiveRoom != null
                                  ? 'Open Live'
                                  : 'Enter Live',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${lounge.listenerCount} listening',
                        style: TextStyle(color: c.textSecondary, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // RECENT ACTIVITY + See All
        Row(
          children: <Widget>[
            Text(
              'RECENT ACTIVITY',
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: () => store.setSection(AppSection.chats),
              child: Text(
                'See All',
                style: TextStyle(
                  color: c.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (recentConvs.isEmpty && channels.isEmpty)
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Text(
                  'No recent activity yet. Tap New Chat or a contact above to start.',
                  style: TextStyle(color: c.textSecondary, fontSize: 13),
                ),
              ),
            ),
          )
        else
          Expanded(
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.cardBorder),
              ),
              child: ListView(
                padding: EdgeInsets.zero,
                physics: const ClampingScrollPhysics(),
                children: <Widget>[
                ...List<Widget>.generate(recentConvs.length, (int i) {
                  final Conversation conv = recentConvs[i];
                  return Column(
                    children: <Widget>[
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          store.selectConversation(conv.id);
                          store.setSection(AppSection.chats);
                          if (MediaQuery.of(context).size.width < 720) {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => MobileChatDetailPage(
                                  store: store,
                                  conversationId: conv.id,
                                ),
                              ),
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: <Widget>[
                              CalyxAvatar(
                                contact: conv.contact,
                                radius: 21,
                                showOnlineDot: !conv.contact.isGroup,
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
                                            conv.contact.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: c.textPrimary,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        if (!conv.contact.isGroup) ...<Widget>[
                                          const SizedBox(width: 6),
                                          Text(
                                            conv.contact.isOnline
                                                ? 'Online'
                                                : 'Offline',
                                            style: TextStyle(
                                              color: conv.contact.isOnline
                                                  ? c.accent
                                                  : c.textMuted,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      conv.lastMessagePreview,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  Text(
                                    conv.lastTime,
                                    style: TextStyle(
                                      color: c.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                  if (conv.unreadCount > 0) ...<Widget>[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.accent,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${conv.unreadCount}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (i < recentConvs.length - 1 || channels.isNotEmpty)
                        Divider(
                          height: 1,
                          indent: 66,
                          color: c.cardBorder.withValues(alpha: 0.65),
                        ),
                    ],
                  );
                }),
                ...channels.map(
                  (CommunityChannel ch) => InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => store.setSection(AppSection.channels),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c.surfaceElevated,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                '#',
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  ch.slug,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  ch.lastMessage.isNotEmpty
                                      ? '${ch.lastSender}: ${ch.lastMessage}'
                                      : ch.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            ch.memberCountLabel,
                            style: TextStyle(
                              color: c.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (nextScheduled != null) ...<Widget>[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.accent.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.calendar_today_rounded,
                    color: c.accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Upcoming Call · ${nextScheduled.dateTimeLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      Text(
                        '${nextScheduled.contactName} · End-to-End Encrypted',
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
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final Contact? target = store.contacts
                        .where(
                          (Contact ct) => ct.name == nextScheduled.contactName,
                        )
                        .firstOrNull;
                    if (target == null) {
                      store.setSection(AppSection.calls);
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CallScreen(
                          contact: target,
                          store: store,
                          initialMode: nextScheduled.isVideo
                              ? CallMode.video
                              : CallMode.voice,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.accentSoft,
                    foregroundColor: c.accent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Join',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
      ),
    );
  }
}

class _HomeQuickTile extends StatelessWidget {
  const _HomeQuickTile({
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
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, color: c.textPrimary, size: 21),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
    );
  }
}

Future<void> _showNewRoomDialog(BuildContext context, CalyxStore store) async {
  final TextEditingController ctrl = TextEditingController(
    text: store.voiceLounge.title,
  );
  final CalyxColors c = context.calyx;
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      return AlertDialog(
        backgroundColor: c.surface,
        title: Text(
          'Start Live Voice Lounge',
          style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: c.textPrimary),
          decoration: const InputDecoration(
            labelText: 'Room Topic',
            hintText: 'Live Voice Lounge',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final String title = ctrl.text.trim().isEmpty
                  ? 'Live Voice Lounge'
                  : ctrl.text.trim();
              Navigator.of(ctx).pop();
              await store.startVoiceLoungeWithTitle(title);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.podcasts_rounded, size: 17),
            label: Text(
              store.voiceLounge.isJoined ? 'Update Room' : 'Start & Join',
            ),
          ),
        ],
      );
    },
  );
}

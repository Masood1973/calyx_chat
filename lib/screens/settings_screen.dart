import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final bool dark = context.isDark;
    final UserAccount? user = store.currentUser;
    final String handleLabel = user?.handle ?? '@calyx.user';

    return calyxFloatingTextLayer(
      context,
      ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Top Bar: Logo + Settings + Theme + Avatar
                Row(
                  children: <Widget>[
                    const CalyxBrandLogo(iconSize: 30, showWordmark: false),
                    const SizedBox(width: 10),
                    Text(
                      'Settings',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: store.toggleThemeMode,
                      icon: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          color: c.accent,
                          size: 18,
                        ),
                      ),
                      tooltip: 'Toggle theme',
                    ),
                    const SizedBox(width: 4),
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
                const SizedBox(height: 14),
                // Profile Summary Card (tapping opens Profile)
                InkWell(
                  onTap: () => store.setSection(AppSection.profile),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: <Widget>[
                        Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: c.accent, width: 2),
                              ),
                              child: CalyxCircleImage(
                                path: store.currentUserAvatarUrl,
                                size: 48,
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: c.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.surface,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                user?.name ?? 'Your CalyxChat Account',
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                  children: <InlineSpan>[
                                    TextSpan(text: '$handleLabel · '),
                                    TextSpan(
                                      text: store.userPresenceStatus,
                                      style: TextStyle(
                                        color: c.accent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: c.textMuted,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const _SectionHeader(label: 'APPEARANCE'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: <Widget>[
                    _SwitchRow(
                      icon: dark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      title: 'Adaptive Theme',
                      subtitle: dark
                          ? 'Botanical Dark Theme'
                          : 'Botanical Light Theme',
                      value: dark,
                      onChanged: (_) => store.toggleThemeMode(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const _SectionHeader(label: 'PRIVACY & SECURITY'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: <Widget>[
                    _SelectorRow(
                      icon: Icons.verified_user_rounded,
                      title: 'Privacy & Security',
                      subtitle: 'End-to-End Encrypted, Disappearing Messages, App Lock, 2FA',
                      valueLabel: '',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PrivacySecurityScreen(store: store),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const _SectionHeader(label: 'SYNC & NOTIFICATIONS'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: <Widget>[
                    _SelectorRow(
                      icon: Icons.devices_rounded,
                      title: 'Linked Devices',
                      subtitle: 'Mobile, Tablet, Desktop & Web · Synced',
                      valueLabel: 'Active',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('All devices synced via CalyxChat'),
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SwitchRow(
                      icon: Icons.notifications_none_rounded,
                      title: 'Push Notifications',
                      subtitle: 'Messages, calls & voice rooms',
                      value: store.pushNotifications,
                      onChanged: store.setPushNotifications,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Storage & Data bar
                Builder(
                  builder: (BuildContext bCtx) {
                    final AppStorageStats stats = store.computeStorageStats();
                    final double ratio = (stats.totalBytes / stats.quotaBytes)
                        .clamp(0.02, 1.0);
                    return InkWell(
                      onTap: () => _showStorageAndDataSheet(context, store),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  'Storage & Data',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${CalyxStore.formatBytes(stats.totalBytes)} / 5.0 GB',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: c.textMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 6,
                                backgroundColor: c.surfaceElevated,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  c.accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 18),
                const _SectionHeader(label: 'CONNECTION'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: <Widget>[
                    _SelectorRow(
                      icon: Icons.dns_outlined,
                      title: 'Server Address',
                      subtitle: store.serverUrl,
                      valueLabel: 'Change',
                      onTap: () => _showServerUrlDialog(context, store),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SelectorRow(
                      icon: Icons.waving_hand_outlined,
                      title: 'Welcome Screen',
                      subtitle: 'App overview, pages showcase & share with friends',
                      valueLabel: '',
                      onTap: store.openOnboarding,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
    );
  }

  Future<void> _showStorageAndDataSheet(
    BuildContext context,
    CalyxStore store,
  ) async {
    final CalyxColors c = context.calyx;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext sCtx, StateSetter setSheetState) {
          final AppStorageStats stats = store.computeStorageStats();
          final double ratio = (stats.totalBytes / stats.quotaBytes).clamp(
            0.01,
            1.0,
          );
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            builder: (_, ScrollController scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.storage_rounded, color: c.accent),
                    const SizedBox(width: 10),
                    Text(
                      'Storage & Data Usage',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: Icon(Icons.close_rounded, color: c.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            CalyxStore.formatBytes(stats.totalBytes),
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'used of 5.0 GB',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: c.surface,
                          valueColor: AlwaysStoppedAnimation<Color>(c.accent),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'STORAGE BREAKDOWN',
                  style: TextStyle(
                    color: c.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 8),
                _StorageCategoryRow(
                  icon: Icons.photo_library_rounded,
                  color: Colors.purpleAccent,
                  label: 'Photos & Videos (${stats.mediaCount})',
                  sizeLabel: CalyxStore.formatBytes(stats.mediaBytes),
                ),
                _StorageCategoryRow(
                  icon: Icons.description_rounded,
                  color: Colors.blueAccent,
                  label: 'Documents & Files (${stats.docCount})',
                  sizeLabel: CalyxStore.formatBytes(stats.docBytes),
                ),
                _StorageCategoryRow(
                  icon: Icons.audiotrack_rounded,
                  color: Colors.orangeAccent,
                  label: 'Voice Notes & Audio (${stats.voiceCount})',
                  sizeLabel: CalyxStore.formatBytes(stats.voiceBytes),
                ),
                _StorageCategoryRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  color: c.accent,
                  label: 'Messages & App Cache (${stats.messageCount} msgs)',
                  sizeLabel: CalyxStore.formatBytes(stats.cacheBytes),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Text(
                      'RECENTLY USED DATA',
                      style: TextStyle(
                        color: c.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () {
                        store.clearAppCache();
                        setSheetState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cleared cached media & data'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.cleaning_services_rounded, size: 16),
                      label: const Text('Clear Cache'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (stats.recentItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Text(
                        'No recent media or files cached yet.',
                        style: TextStyle(color: c.textSecondary, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ...stats.recentItems.map(
                    (RecentDataUsageItem item) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 17,
                        backgroundColor: c.accent.withValues(alpha: 0.14),
                        child: Icon(
                          item.category == 'Audio'
                              ? Icons.audiotrack_rounded
                              : (item.category == 'Document'
                                    ? Icons.description_rounded
                                    : Icons.image_rounded),
                          size: 17,
                          color: c.accent,
                        ),
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        item.subtitle,
                        style: TextStyle(color: c.textSecondary, fontSize: 11.5),
                      ),
                      trailing: Text(
                        CalyxStore.formatBytes(item.sizeBytes),
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StorageCategoryRow extends StatelessWidget {
  const _StorageCategoryRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.sizeLabel,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String sizeLabel;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: c.textPrimary, fontSize: 13),
            ),
          ),
          Text(
            sizeLabel,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final UserAccount? user = store.currentUser;
    final String cleanHandle = (user?.handle ?? '@calyx.user').replaceFirst(
      '@',
      '',
    );
    final String inviteUrl = 'calyxchat.app/$cleanHandle';

    return calyxFloatingTextLayer(
      context,
      ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Top Bar: Logo + Profile + Settings gear + Edit pill
                Row(
                  children: <Widget>[
                    const CalyxBrandLogo(iconSize: 30, showWordmark: false),
                    const SizedBox(width: 10),
                    Text(
                      'Profile',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => store.setSection(AppSection.settings),
                      icon: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.settings_outlined,
                          color: c.textSecondary,
                          size: 18,
                        ),
                      ),
                      tooltip: 'Settings',
                    ),
                    if (store.isAuthenticated) ...<Widget>[
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () => _showEditProfileDialog(context, store),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            'Edit',
                            style: TextStyle(
                              color: c.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                // Hero Profile Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: <Widget>[
                      InkWell(
                        onTap: store.isAuthenticated
                            ? () => _showEditProfileDialog(context, store)
                            : null,
                        borderRadius: BorderRadius.circular(42),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: c.accent, width: 2.5),
                              ),
                              child: CalyxCircleImage(
                                path: store.currentUserAvatarUrl,
                                size: 74,
                              ),
                            ),
                            Positioned(
                              right: 2,
                              bottom: 2,
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: c.accent,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.surface,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        user?.name ?? 'Your CalyxChat Account',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user?.handle ?? '@calyx.user',
                        style: TextStyle(color: c.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${(user != null && user.bio.isNotEmpty) ? user.bio : 'Connecting naturally'} · ${store.userPresenceStatus}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(height: 1, color: c.cardBorder),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: <Widget>[
                          _ProfileStat(
                            value: '${store.contacts.length}',
                            label: 'Contacts',
                          ),
                          _ProfileStat(
                            value: '${store.channels.length}',
                            label: 'Channels',
                          ),
                          _ProfileStat(
                            value: '${store.sharedMedia.length}',
                            label: 'Shared Files',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Status Pills: Available | In a Meeting | Focus Mode
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <String>['Available', 'In a Meeting', 'Focus Mode']
                      .map((String status) {
                        final bool selected =
                            store.userPresenceStatus == status;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: InkWell(
                            onTap: () => store.setUserPresenceStatus(status),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    status,
                                    style: TextStyle(
                                      color: selected
                                          ? c.accent
                                          : c.textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: selected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                  if (selected)
                                    Container(
                                      margin: const EdgeInsets.only(top: 2),
                                      width: 14,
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
                      })
                      .toList(),
                ),
                const SizedBox(height: 14),
                // Phone, Email & Encryption Safety Card
                _SettingsCard(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Phone',
                            style: TextStyle(color: c.textMuted, fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (user != null && user.phone.isNotEmpty)
                                ? user.phone
                                : 'Not set',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Email',
                            style: TextStyle(color: c.textMuted, fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (user != null && user.email.isNotEmpty)
                                ? user.email
                                : 'Not set',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Encryption Safety',
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Verified · Zero-Knowledge Keys',
                                  style: TextStyle(
                                    color: c.accent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.verified_user_outlined,
                            color: c.accent,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Share CalyxChat ID Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.qr_code_2_rounded,
                          color: c.accent,
                          size: 56,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Share CalyxChat ID',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              inviteUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed: () {
                                Clipboard.setData(
                                  ClipboardData(text: 'https://$inviteUrl'),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Copied https://$inviteUrl'),
                                  ),
                                );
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
                              child: const Text(
                                'Copy Invite Link',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Sign Out Button
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: store.isAuthLoading ? null : store.logout,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444)
                          .withValues(alpha: 0.14),
                      foregroundColor: const Color(0xFFEF4444),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Sign Out',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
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
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Column(
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(color: c.textSecondary, fontSize: 11.5)),
      ],
    );
  }
}

class PrivacySecurityScreen extends StatefulWidget {
  const PrivacySecurityScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<PrivacySecurityScreen> createState() => _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends State<PrivacySecurityScreen> {
  bool _searching = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final CalyxColors c = context.calyx;
        final SecuritySettings sec = widget.store.security;
        final String q = _query.trim().toLowerCase();
        bool matches(String label) =>
            q.isEmpty || label.toLowerCase().contains(q);

        return Scaffold(
          backgroundColor: c.canvas,
          appBar: AppBar(
            backgroundColor: c.canvas,
            elevation: 0,
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: c.accent,
                size: 20,
              ),
            ),
            centerTitle: true,
            title: _searching
                ? TextField(
                    autofocus: true,
                    onChanged: (String v) => setState(() => _query = v),
                    style: TextStyle(color: c.textPrimary, fontSize: 15),
                    decoration: InputDecoration(
                      hintText: 'Search privacy & security...',
                      hintStyle: TextStyle(color: c.textMuted, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  )
                : Text(
                    'Privacy & Security',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 17.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
            actions: <Widget>[
              IconButton(
                onPressed: () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) _query = '';
                  });
                },
                icon: Icon(
                  _searching ? Icons.close_rounded : Icons.search_rounded,
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
            children: <Widget>[
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const _SectionHeader(label: 'SECURITY FEATURES'),
                      const SizedBox(height: 8),
                      _SettingsCard(
                        children: <Widget>[
                          if (matches('End-to-End Encrypted'))
                            _SwitchRow(
                              icon: Icons.verified_user_rounded,
                              title: 'End-to-End Encrypted',
                              subtitle: 'All calls & messages are encrypted',
                              value: sec.e2eEncrypted,
                              onChanged: (bool v) =>
                                  widget.store.updateSecurity(
                                    sec.copyWith(e2eEncrypted: v),
                                  ),
                            ),
                          if (matches('End-to-End Encrypted') &&
                              matches('Disappearing Messages'))
                            Divider(height: 1, color: c.cardBorder),
                          if (matches('Disappearing Messages'))
                            _SelectorRow(
                              icon: Icons.timer_outlined,
                              title: 'Disappearing Messages',
                              subtitle: 'Off / 24h / 7d',
                              valueLabel: sec.disappearingMessages,
                              onTap: () => _pickSecurityOption(
                                context,
                                title: 'Disappearing Messages',
                                options: const <String>[
                                  'Off',
                                  '24 Hours',
                                  '7 Days',
                                ],
                                current: sec.disappearingMessages,
                                onSelected: (String val) =>
                                    widget.store.updateSecurity(
                                      sec.copyWith(disappearingMessages: val),
                                    ),
                              ),
                            ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 6,
                          top: 6,
                          bottom: 14,
                        ),
                        child: Text(
                          'Set messages to auto-delete after viewing',
                          style: TextStyle(color: c.textMuted, fontSize: 12),
                        ),
                      ),
                      _SettingsCard(
                        children: <Widget>[
                          if (matches('Biometric App Lock'))
                            _SwitchRow(
                              icon: Icons.fingerprint_rounded,
                              title: 'Biometric App Lock',
                              subtitle: widget.store.isAppLockEnabled
                                  ? '4-digit PIN & Biometrics active'
                                  : 'Face ID / Fingerprint & PIN',
                              value: widget.store.isAppLockEnabled,
                              onChanged: (bool v) {
                                if (v) {
                                  _showSetAppPinDialog(context, widget.store);
                                } else {
                                  widget.store.disableAppLock();
                                }
                              },
                            ),
                          if (widget.store.isAppLockEnabled &&
                              matches('Auto-Lock')) ...<Widget>[
                            Divider(height: 1, color: c.cardBorder),
                            _SelectorRow(
                              icon: Icons.lock_clock_outlined,
                              title: 'Auto-Lock',
                              subtitle: 'Lock after leaving app',
                              valueLabel: widget.store.appLockTimeoutLabel,
                              onTap: () => _pickSecurityOption(
                                context,
                                title: 'Auto-Lock',
                                options: const <String>[
                                  'Immediately',
                                  '1 Minute',
                                  '5 Minutes',
                                ],
                                current: widget.store.appLockTimeoutLabel,
                                onSelected: (String val) {
                                  final int sec = val == 'Immediately'
                                      ? 0
                                      : (val == '1 Minute' ? 60 : 300);
                                  widget.store.setAppLockTimeout(sec);
                                },
                              ),
                            ),
                            Divider(height: 1, color: c.cardBorder),
                            _SelectorRow(
                              icon: Icons.pin_outlined,
                              title: 'Change App PIN',
                              subtitle: 'Update your 4-digit unlock PIN',
                              valueLabel: 'Change',
                              onTap: () =>
                                  _showSetAppPinDialog(context, widget.store),
                            ),
                            Divider(height: 1, color: c.cardBorder),
                            _SelectorRow(
                              icon: Icons.lock_outline_rounded,
                              title: 'Lock App Now',
                              subtitle: 'Test lock screen immediately',
                              valueLabel: 'Lock',
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.store.lockAppNow();
                              },
                            ),
                          ],
                          if (matches('Biometric App Lock') &&
                              matches('Two-Step Verification'))
                            Divider(height: 1, color: c.cardBorder),
                          if (matches('Two-Step Verification'))
                            _SelectorRow(
                              icon: Icons.key_rounded,
                              title: 'Two-Step Verification',
                              subtitle: 'Additional 6-digit PIN on login',
                              valueLabel:
                                  (widget.store.currentUser?.twoStepEnabled ??
                                      sec.twoStepVerification)
                                  ? 'Enabled'
                                  : 'Off',
                              onTap: () => _showTwoStepDialog(
                                context,
                                widget.store,
                                isCurrentlyEnabled:
                                    widget.store.currentUser?.twoStepEnabled ??
                                    sec.twoStepVerification,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      const _SectionHeader(label: 'PRIVACY CONTROLS'),
                      const SizedBox(height: 8),
                      _SettingsCard(
                        children: <Widget>[
                          if (matches('Last Seen & Online'))
                            _SelectorRow(
                              icon: Icons.visibility_outlined,
                              title: 'Last Seen & Online',
                              subtitle: sec.lastSeenPrivacy,
                              valueLabel: '',
                              onTap: () => _pickSecurityOption(
                                context,
                                title: 'Last Seen & Online',
                                options: const <String>[
                                  'Everyone',
                                  'My Contacts',
                                  'Nobody',
                                ],
                                current: sec.lastSeenPrivacy,
                                onSelected: (String val) =>
                                    widget.store.updateSecurity(
                                      sec.copyWith(lastSeenPrivacy: val),
                                    ),
                              ),
                            ),
                          if (matches('Last Seen & Online') &&
                              matches('Read Receipts'))
                            Divider(height: 1, color: c.cardBorder),
                          if (matches('Read Receipts'))
                            _SwitchRow(
                              icon: Icons.check_box_rounded,
                              title: 'Read Receipts',
                              subtitle: 'Show when messages are read',
                              value: sec.readReceipts,
                              onChanged: (bool v) =>
                                  widget.store.updateSecurity(
                                    sec.copyWith(readReceipts: v),
                                  ),
                            ),
                          if (matches('Read Receipts') &&
                              matches('Blocked Contacts'))
                            Divider(height: 1, color: c.cardBorder),
                          if (matches('Blocked Contacts'))
                            _SelectorRow(
                              icon: Icons.block_rounded,
                              title: 'Blocked Contacts',
                              subtitle:
                                  '${widget.store.blockedContactsCount} contacts blocked',
                              valueLabel: '',
                              onTap: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '${widget.store.blockedContactsCount} blocked contacts',
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const EncryptedShieldCard(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _pickSecurityOption(
  BuildContext context, {
  required String title,
  required List<String> options,
  required String current,
  required ValueChanged<String> onSelected,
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
              Text(
                title,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ...options.map((String opt) {
                final bool selected = opt == current;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    opt,
                    style: TextStyle(
                      color: selected ? c.accent : c.textPrimary,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: selected
                      ? Icon(Icons.check_circle_rounded, color: c.accent)
                      : null,
                  onTap: () {
                    onSelected(opt);
                    Navigator.of(ctx).pop();
                  },
                );
              }),
            ],
          ),
        ),
      );
    },
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: TextStyle(
          color: context.calyx.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(children: children),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: c.accent, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _SelectorRow extends StatelessWidget {
  const _SelectorRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String valueLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: c.textSecondary, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (valueLabel.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  valueLabel,
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Icon(Icons.chevron_right_rounded, color: c.textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

Future<void> _showServerUrlDialog(
  BuildContext context,
  CalyxStore store,
) async {
  final TextEditingController ctrl = TextEditingController(
    text: store.serverUrl,
  );
  final String? result = await showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: const Text('Server Address'),
      content: TextField(
        controller: ctrl,
        decoration: const InputDecoration(
          labelText: 'PC IP or URL',
          hintText: 'e.g. 10.193.123.207 or http://192.168.1.5:3001',
        ),
        keyboardType: TextInputType.url,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (result != null) {
    await store.setServerUrl(result);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Server updated to ${store.serverUrl}')),
      );
    }
  }
}

Future<void> _showEditProfileDialog(
  BuildContext context,
  CalyxStore store,
) async {
  final UserAccount? user = store.currentUser;
  if (user == null) return;

  final TextEditingController nameCtrl = TextEditingController(text: user.name);
  final TextEditingController handleCtrl = TextEditingController(
    text: user.handle,
  );
  final TextEditingController bioCtrl = TextEditingController(text: user.bio);
  String? errorMsg;
  bool saving = false;

  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      final CalyxColors c = ctx.calyx;
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return AlertDialog(
            backgroundColor: c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Edit Profile',
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      CalyxCircleImage(
                        path: store.currentUserAvatarUrl,
                        size: 56,
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                final FilePickerResult? picked =
                                    await FilePicker.platform.pickFiles(
                                      type: FileType.image,
                                      withData: true,
                                    );
                                if (picked == null || picked.files.isEmpty) {
                                  return;
                                }
                                final PlatformFile f = picked.files.first;
                                Uint8List? bytes = f.bytes;
                                if (bytes == null || bytes.isEmpty) {
                                  try {
                                    bytes = await f.xFile.readAsBytes();
                                  } catch (_) {}
                                }
                                if (bytes == null || bytes.isEmpty) {
                                  if (ctx.mounted) {
                                    setState(() {
                                      errorMsg = 'Could not read selected image.';
                                    });
                                  }
                                  return;
                                }
                                setState(() {
                                  saving = true;
                                  errorMsg = null;
                                });
                                final String? err = await store
                                    .updateProfileImage(
                                      fileName: f.name,
                                      bytes: bytes,
                                    );
                                if (!ctx.mounted) return;
                                setState(() {
                                  saving = false;
                                  errorMsg = err;
                                });
                                if (err == null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Profile picture updated!'),
                                    ),
                                  );
                                }
                              },
                        icon: Icon(
                          Icons.photo_camera_outlined,
                          size: 18,
                          color: c.accent,
                        ),
                        label: const Text('Change Photo'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(color: c.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Display Name',
                      hintText: 'Your name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: handleCtrl,
                    style: TextStyle(color: c.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Handle',
                      hintText: '@username',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    style: TextStyle(color: c.textPrimary),
                    decoration: const InputDecoration(
                      labelText: 'Bio',
                      hintText: 'A short status or bio',
                    ),
                  ),
                  if (errorMsg != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: const TextStyle(
                        color: Colors.redAccent,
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
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final String name = nameCtrl.text.trim();
                        final String handle = handleCtrl.text.trim();
                        final String bio = bioCtrl.text.trim();
                        if (name.isEmpty) {
                          setState(() => errorMsg = 'Name cannot be empty.');
                          return;
                        }
                        if (handle.isEmpty) {
                          setState(() => errorMsg = 'Handle cannot be empty.');
                          return;
                        }
                        setState(() {
                          saving = true;
                          errorMsg = null;
                        });
                        final String? err = await store.updateProfile(
                          name: name,
                          handle: handle,
                          bio: bio,
                        );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setState(() {
                            saving = false;
                            errorMsg = err;
                          });
                        } else {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Profile updated')),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Colors.white,
                ),
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save'),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<void> _showSetAppPinDialog(
  BuildContext context,
  CalyxStore store,
) async {
  final TextEditingController pinCtrl = TextEditingController();
  final TextEditingController confirmCtrl = TextEditingController();
  String? errorMsg;
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      final CalyxColors c = ctx.calyx;
      return StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setState) {
          return AlertDialog(
            backgroundColor: c.surface,
            title: Text(
              store.hasAppLockPin ? 'Change App PIN' : 'Set 4-Digit App PIN',
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: pinCtrl,
                  autofocus: true,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(color: c.textPrimary, letterSpacing: 6),
                  decoration: const InputDecoration(
                    labelText: '4-Digit PIN',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(color: c.textPrimary, letterSpacing: 6),
                  decoration: const InputDecoration(
                    labelText: 'Confirm 4-Digit PIN',
                    counterText: '',
                  ),
                ),
                if (errorMsg != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: TextStyle(color: c.danger, fontSize: 12.5),
                  ),
                ],
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final String p1 = pinCtrl.text.trim();
                  final String p2 = confirmCtrl.text.trim();
                  if (p1.length != 4) {
                    setState(() => errorMsg = 'Enter a 4-digit PIN');
                    return;
                  }
                  if (p1 != p2) {
                    setState(() => errorMsg = 'PINs do not match');
                    return;
                  }
                  await store.enableAppLock(p1);
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('App Lock enabled (PIN & Biometrics)'),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Save PIN'),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<void> _showTwoStepDialog(
  BuildContext context,
  CalyxStore store, {
  required bool isCurrentlyEnabled,
}) async {
  if (!isCurrentlyEnabled) {
    await _showSetTwoStepPinDialog(context, store);
    return;
  }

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
              Text(
                'Two-Step Verification',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your account is protected with a 6-digit 2FA PIN.',
                style: TextStyle(color: c.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(Icons.pin_outlined, color: c.accent),
                title: Text(
                  'Change 6-Digit 2FA PIN',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showSetTwoStepPinDialog(context, store);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(Icons.lock_open_rounded, color: c.danger),
                title: Text(
                  'Turn Off Two-Step Verification',
                  style: TextStyle(
                    color: c.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showDisableTwoStepDialog(context, store);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _showSetTwoStepPinDialog(
  BuildContext context,
  CalyxStore store,
) async {
  final TextEditingController pinCtrl = TextEditingController();
  final TextEditingController confirmCtrl = TextEditingController();
  String? errorMsg;
  bool saving = false;
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      final CalyxColors c = ctx.calyx;
      return StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setState) {
          return AlertDialog(
            backgroundColor: c.surface,
            title: Text(
              'Set 6-Digit 2FA PIN',
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: pinCtrl,
                  autofocus: true,
                  obscureText: true,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(color: c.textPrimary, letterSpacing: 4),
                  decoration: const InputDecoration(
                    labelText: '6-Digit 2FA PIN',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(color: c.textPrimary, letterSpacing: 4),
                  decoration: const InputDecoration(
                    labelText: 'Confirm 6-Digit PIN',
                    counterText: '',
                  ),
                ),
                if (errorMsg != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: TextStyle(color: c.danger, fontSize: 12.5),
                  ),
                ],
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final String p1 = pinCtrl.text.trim();
                        final String p2 = confirmCtrl.text.trim();
                        if (p1.length != 6) {
                          setState(() => errorMsg = 'Enter a 6-digit PIN');
                          return;
                        }
                        if (p1 != p2) {
                          setState(() => errorMsg = 'PINs do not match');
                          return;
                        }
                        setState(() {
                          saving = true;
                          errorMsg = null;
                        });
                        final String? err = await store.setTwoStepVerification(
                          enabled: true,
                          pin: p1,
                        );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setState(() {
                            saving = false;
                            errorMsg = err;
                          });
                        } else {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Two-Step Verification enabled'),
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Colors.white,
                ),
                child: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Enable 2FA'),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<void> _showDisableTwoStepDialog(
  BuildContext context,
  CalyxStore store,
) async {
  final TextEditingController currentCtrl = TextEditingController();
  String? errorMsg;
  bool saving = false;
  await showDialog<void>(
    context: context,
    builder: (BuildContext ctx) {
      final CalyxColors c = ctx.calyx;
      return StatefulBuilder(
        builder: (BuildContext ctx, StateSetter setState) {
          return AlertDialog(
            backgroundColor: c.surface,
            title: Text(
              'Turn Off 2FA',
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: currentCtrl,
                  autofocus: true,
                  obscureText: true,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(color: c.textPrimary, letterSpacing: 4),
                  decoration: const InputDecoration(
                    labelText: 'Current 6-Digit 2FA PIN',
                    counterText: '',
                  ),
                ),
                if (errorMsg != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: TextStyle(color: c.danger, fontSize: 12.5),
                  ),
                ],
              ],
            ),
            actions: <Widget>[
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: saving
                    ? null
                    : () async {
                        final String cur = currentCtrl.text.trim();
                        if (cur.length != 6) {
                          setState(
                            () => errorMsg = 'Enter your current 6-digit PIN',
                          );
                          return;
                        }
                        setState(() {
                          saving = true;
                          errorMsg = null;
                        });
                        final String? err = await store.setTwoStepVerification(
                          enabled: false,
                          currentPin: cur,
                        );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setState(() {
                            saving = false;
                            errorMsg = err;
                          });
                        } else {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Two-Step Verification turned off'),
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.danger,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Turn Off'),
              ),
            ],
          );
        },
      );
    },
  );
}

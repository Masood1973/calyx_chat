import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'call_screen.dart';

class CallsScreen extends StatelessWidget {
  const CallsScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Contact? primary = store.contacts.firstOrNull;
    final Contact? group =
        store.contacts.where((Contact item) => item.isGroup).firstOrNull ??
        primary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'Calls',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const Spacer(),
            const EncryptedBanner(text: 'HD Encrypted'),
          ],
        ),
        const SizedBox(height: 16),
        // Quick launch hero cards for HD Voice & Video
        Row(
          children: <Widget>[
            Expanded(
              child: _CallQuickCard(
                icon: Icons.graphic_eq_rounded,
                title: 'HD Voice Call',
                subtitle: primary != null
                    ? 'Call ${primary.name}'
                    : 'No contacts yet',
                onTap: primary == null
                    ? () {}
                    : () {
                        store.logCall(primary, isVideo: false);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CallScreen(
                              contact: primary,
                              store: store,
                              initialMode: CallMode.voice,
                            ),
                          ),
                        );
                      },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _CallQuickCard(
                icon: Icons.videocam_rounded,
                title: 'HD Video Call',
                subtitle: group != null
                    ? (group.isGroup
                          ? 'Design Sync (4)'
                          : 'Video ${group.name}')
                    : 'No contacts yet',
                highlighted: true,
                onTap: group == null
                    ? () {}
                    : () {
                        store.logCall(
                          group,
                          isVideo: true,
                          isGroup: group.isGroup,
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CallScreen(
                              contact: group,
                              store: store,
                              initialMode: group.isGroup
                                  ? CallMode.groupVideo
                                  : CallMode.video,
                            ),
                          ),
                        );
                      },
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'RECENT ENCRYPTED CALLS',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        ...store.callRecords.map((CallRecord rec) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: <Widget>[
                CalyxAvatar(contact: rec.contact, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        rec.contact.name,
                        style: TextStyle(
                          color: rec.isMissed ? c.danger : c.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: <Widget>[
                          Icon(
                            rec.isMissed
                                ? Icons.call_missed_rounded
                                : (rec.isIncoming
                                      ? Icons.call_received_rounded
                                      : Icons.call_made_rounded),
                            size: 13,
                            color: rec.isMissed ? c.danger : c.accent,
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
                          initialMode: rec.isGroup
                              ? CallMode.groupVideo
                              : (rec.isVideo ? CallMode.video : CallMode.voice),
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    rec.isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                    color: c.accent,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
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
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: highlighted ? c.accent : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: highlighted ? null : Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: highlighted
                    ? Colors.white.withValues(alpha: 0.2)
                    : c.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: highlighted ? Colors.white : c.accent,
                size: 20,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                color: highlighted ? Colors.white : c.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: highlighted
                    ? Colors.white.withValues(alpha: 0.85)
                    : c.textSecondary,
                fontSize: 12,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Shared Files & Media (142)',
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
            child: GridView.builder(
              itemCount: store.sharedMedia.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: 0.92,
              ),
              itemBuilder: (BuildContext context, int i) {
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

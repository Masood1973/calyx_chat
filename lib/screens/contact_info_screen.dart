import 'package:flutter/material.dart';

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart';
import 'call_screen.dart';

class ContactInfoScreen extends StatelessWidget {
  const ContactInfoScreen({
    super.key,
    required this.store,
    required this.contact,
    this.embedded = false,
  });

  final CalyxStore store;
  final Contact contact;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Contact liveContact = store.contacts.firstWhere(
      (item) => item.id == contact.id,
      orElse: () => contact,
    );

    final Widget content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: <Widget>[
              CalyxAvatar(
                contact: liveContact,
                radius: 48,
                showRing: true,
                showOnlineDot: true,
                useHd: true,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Text(
                    liveContact.name,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (liveContact.isVerified) ...<Widget>[
                    const SizedBox(width: 6),
                    Icon(Icons.verified_rounded, color: c.accent, size: 20),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                liveContact.handle,
                style: TextStyle(color: c.textSecondary, fontSize: 13.5),
              ),
              const SizedBox(height: 4),
              Text(
                liveContact.statusText,
                style: TextStyle(
                  color: c.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              // 4 quick action buttons matching Contact Info reference
              Row(
                children: <Widget>[
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.chat_bubble_rounded,
                      label: 'Message',
                      onTap: () {
                        store.selectContactById(liveContact.id);
                        if (!embedded && Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.call_rounded,
                      label: 'Audio Call',
                      onTap: () {
                        store.logCall(liveContact, isVideo: false);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CallScreen(
                              contact: liveContact,
                              initialMode: CallMode.voice,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionTile(
                      icon: Icons.videocam_rounded,
                      label: 'Video Call',
                      onTap: () {
                        store.logCall(
                          liveContact,
                          isVideo: true,
                          isGroup: liveContact.isGroup,
                        );
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CallScreen(
                              contact: liveContact,
                              initialMode: liveContact.isGroup
                                  ? CallMode.groupVideo
                                  : CallMode.video,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickActionTile(
                      icon: liveContact.muted
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_rounded,
                      label: liveContact.muted ? 'Unmute' : 'Mute',
                      active: liveContact.muted,
                      onTap: () => store.toggleMuteContact(liveContact.id),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Phone, Handle, Bio Card
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _InfoRow(label: liveContact.phone, isPrimary: true),
                    Divider(height: 1, color: c.cardBorder),
                    _InfoRow(label: liveContact.handle),
                    Divider(height: 1, color: c.cardBorder),
                    _InfoRow(label: liveContact.bio),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Shared Media & Files (142)
              Container(
                width: double.infinity,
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          'Shared Media & Files (${liveContact.sharedMediaCount})',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 15,
                          color: c.accent,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 68,
                      child: Row(
                        children: <Widget>[
                          ...store.sharedMedia.take(4).map((
                            SharedMediaItem item,
                          ) {
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.asset(
                                    item.assetPath,
                                    height: 68,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            );
                          }),
                          InkWell(
                            onTap: () {
                              store.setSection(AppSection.files);
                              if (!embedded && Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                            },
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 58,
                              height: 68,
                              decoration: BoxDecoration(
                                color: c.surfaceElevated,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: c.cardBorder),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: c.textPrimary,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'View All',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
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
              if (liveContact.isGroup) ...<Widget>[
                Builder(
                  builder: (BuildContext context) {
                    final Conversation? groupConv = store.conversations
                        .where((conv) => conv.contact.id == liveContact.id)
                        .firstOrNull;
                    final bool onlyAdmins =
                        groupConv?.onlyAdminsCanSend ?? false;
                    final bool approveNew =
                        groupConv?.approveNewMembers ?? false;
                    final String inviteUrl =
                        groupConv?.inviteLink ??
                        'https://calyx.chat/invite/${liveContact.id}';
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'GROUP ADMIN & PERMISSIONS',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              'Only Admins Can Send',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            value: onlyAdmins,
                            activeThumbColor: c.accent,
                            onChanged: (bool val) {
                              if (groupConv != null) {
                                store.updateGroupSettings(
                                  groupConv.id,
                                  onlyAdminsCanSend: val,
                                );
                              }
                            },
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              'Approve New Members',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            value: approveNew,
                            activeThumbColor: c.accent,
                            onChanged: (bool val) {
                              if (groupConv != null) {
                                store.updateGroupSettings(
                                  groupConv.id,
                                  approveNewMembers: val,
                                );
                              }
                            },
                          ),
                          Divider(height: 1, color: c.cardBorder),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.link_rounded, color: c.accent),
                            title: Text(
                              'Invite via Link',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              inviteUrl,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                            onTap: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Invite link copied: $inviteUrl',
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              // Share / Block / Report card
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  children: <Widget>[
                    ListTile(
                      dense: true,
                      title: Text(
                        'Share Contact',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      trailing: Icon(
                        Icons.ios_share_rounded,
                        size: 18,
                        color: c.textSecondary,
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Shared ${liveContact.name} (${liveContact.handle})',
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    ListTile(
                      dense: true,
                      title: Text(
                        liveContact.isGroup
                            ? 'Exit Group'
                            : (liveContact.blocked
                                  ? 'Unblock Contact'
                                  : 'Block Contact'),
                        style: TextStyle(
                          color: c.danger,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () {
                        store.toggleBlockContact(liveContact.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              liveContact.isGroup
                                  ? 'Exited ${liveContact.name}'
                                  : (liveContact.blocked
                                        ? '${liveContact.name} unblocked'
                                        : '${liveContact.name} blocked'),
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    ListTile(
                      dense: true,
                      title: Text(
                        liveContact.isGroup ? 'Report Group' : 'Report Contact',
                        style: TextStyle(
                          color: c.danger,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Report submitted for ${liveContact.handle}',
                            ),
                          ),
                        );
                      },
                    ),
                    if (!liveContact.isGroup) ...<Widget>[
                      Divider(height: 1, color: c.cardBorder),
                      ListTile(
                        dense: true,
                        title: Text(
                          'Delete Contact',
                          style: TextStyle(
                            color: c.danger,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: c.danger,
                        ),
                        onTap: () async {
                          final bool? ok = await showDialog<bool>(
                            context: context,
                            builder: (BuildContext ctx) => AlertDialog(
                              backgroundColor: c.surface,
                              title: Text(
                                'Delete ${liveContact.name}?',
                                style: TextStyle(color: c.textPrimary),
                              ),
                              content: Text(
                                'This will remove this contact and its chat from your list.',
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
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            store.deleteContact(liveContact.id);
                            if (!embedded &&
                                context.mounted &&
                                Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            }
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (embedded) return content;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Contact Info',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        centerTitle: true,
        actions: <Widget>[
          IconButton(
            tooltip: 'Edit Contact',
            onPressed: () => _showEditContactDialog(context, liveContact),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
          PopupMenuButton<String>(
            tooltip: 'More Options',
            icon: const Icon(Icons.more_horiz_rounded),
            color: c.surface,
            onSelected: (String value) async {
              switch (value) {
                case 'edit':
                  await _showEditContactDialog(context, liveContact);
                case 'mute':
                  store.toggleMuteContact(liveContact.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          liveContact.muted
                              ? 'Unmuted ${liveContact.name}'
                              : 'Muted ${liveContact.name}',
                        ),
                      ),
                    );
                  }
                case 'share':
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Contact card ready: ${liveContact.name} (${liveContact.handle})',
                      ),
                    ),
                  );
                case 'block':
                  store.toggleBlockContact(liveContact.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          liveContact.blocked
                              ? 'Unblocked ${liveContact.name}'
                              : 'Blocked ${liveContact.name}',
                        ),
                      ),
                    );
                  }
                case 'delete':
                  final bool? ok = await showDialog<bool>(
                    context: context,
                    builder: (BuildContext ctx) => AlertDialog(
                      backgroundColor: c.surface,
                      title: Text(
                        'Delete ${liveContact.name}?',
                        style: TextStyle(color: c.textPrimary),
                      ),
                      content: Text(
                        'This will remove this contact and its chat from your list.',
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
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    store.deleteContact(liveContact.id);
                    if (context.mounted && Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                  }
              }
            },
            itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'edit',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.edit_outlined, size: 18, color: c.textPrimary),
                    const SizedBox(width: 10),
                    Text(
                      'Edit Contact',
                      style: TextStyle(color: c.textPrimary),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'share',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.share_outlined, size: 18, color: c.textPrimary),
                    const SizedBox(width: 10),
                    Text(
                      'Share Contact',
                      style: TextStyle(color: c.textPrimary),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'mute',
                child: Row(
                  children: <Widget>[
                    Icon(
                      liveContact.muted
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                      size: 18,
                      color: c.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      liveContact.muted ? 'Unmute' : 'Mute Notifications',
                      style: TextStyle(color: c.textPrimary),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'block',
                child: Row(
                  children: <Widget>[
                    Icon(Icons.block_rounded, size: 18, color: c.danger),
                    const SizedBox(width: 10),
                    Text(
                      liveContact.blocked ? 'Unblock Contact' : 'Block Contact',
                      style: TextStyle(color: c.danger),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: c.danger,
                    ),
                    const SizedBox(width: 10),
                    Text('Delete Contact', style: TextStyle(color: c.danger)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: content,
    );
  }

  Future<void> _showEditContactDialog(
    BuildContext context,
    Contact liveContact,
  ) async {
    final CalyxColors c = context.calyx;
    final TextEditingController nameCtrl = TextEditingController(
      text: liveContact.name,
    );
    final TextEditingController handleCtrl = TextEditingController(
      text: liveContact.handle,
    );
    final TextEditingController phoneCtrl = TextEditingController(
      text: liveContact.phone,
    );
    final TextEditingController bioCtrl = TextEditingController(
      text: liveContact.bio,
    );

    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: c.surface,
        title: Text(
          liveContact.isGroup ? 'Edit Group Info' : 'Edit Contact Info',
          style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Name',
                  labelStyle: TextStyle(color: c.textSecondary),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: handleCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Username / Handle',
                  labelStyle: TextStyle(color: c.textSecondary),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                style: TextStyle(color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Phone / Email',
                  labelStyle: TextStyle(color: c.textSecondary),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bioCtrl,
                maxLines: 2,
                style: TextStyle(color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'About / Bio',
                  labelStyle: TextStyle(color: c.textSecondary),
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
              store.updateContactInfo(
                liveContact.id,
                name: nameCtrl.text,
                handle: handleCtrl.text,
                phone: phoneCtrl.text,
                bio: bioCtrl.text,
              );
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Contact information updated')),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
        decoration: BoxDecoration(
          color: active ? c.accentSoft : c.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? c.accent.withValues(alpha: 0.5) : c.cardBorder,
          ),
        ),
        child: Column(
          children: <Widget>[
            Icon(icon, size: 20, color: active ? c.accent : c.textPrimary),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: active ? c.accent : c.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, this.isPrimary = false});

  final String label;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Text(
        label,
        style: TextStyle(
          color: isPrimary ? c.textPrimary : c.textSecondary,
          fontSize: 14,
          fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    );
  }
}

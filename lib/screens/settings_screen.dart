import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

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

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
      children: <Widget>[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'Account & Settings',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const Spacer(),
                    ThemeTogglePill(
                      isDark: dark,
                      onToggle: store.toggleThemeMode,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Profile View & Update card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          InkWell(
                            onTap: store.isAuthenticated
                                ? () => _showEditProfileDialog(context, store)
                                : null,
                            borderRadius: BorderRadius.circular(32),
                            child: Stack(
                              children: <Widget>[
                                ClipOval(
                                  child:
                                      store.currentUserAvatarUrl.startsWith(
                                        'http',
                                      )
                                      ? Image.network(
                                          store.currentUserAvatarUrl,
                                          width: 58,
                                          height: 58,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              Image.asset(
                                                'assets/avatars/you.jpg',
                                                width: 58,
                                                height: 58,
                                                fit: BoxFit.cover,
                                              ),
                                        )
                                      : Image.asset(
                                          store.currentUserAvatarUrl,
                                          width: 58,
                                          height: 58,
                                          fit: BoxFit.cover,
                                        ),
                                ),
                                if (store.isAuthenticated)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: c.accent,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: c.surface,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt_rounded,
                                        size: 11,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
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
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user != null
                                      ? '${user.handle} · ${user.email}'
                                      : 'Synced · Android, iOS, Tablets, Desktop & Web',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                                if (user != null &&
                                    user.phone.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    user.phone,
                                    style: TextStyle(
                                      color: c.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (user != null && user.bio.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Text(
                          user.bio,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      if (store.isAuthenticated) ...<Widget>[
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 40,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _showEditProfileDialog(context, store),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.accent,
                              backgroundColor: c.accentSoft,
                              side: BorderSide(
                                color: c.accent.withValues(alpha: 0.35),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: const Text(
                              'View & Update Profile',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const _SectionHeader(label: 'SETTINGS'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: <Widget>[
                    _SelectorRow(
                      icon: Icons.verified_user_rounded,
                      title: 'Privacy & Security',
                      subtitle:
                          'E2E Encryption, App Lock, 2FA, Blocked Contacts',
                      valueLabel: '',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PrivacySecurityScreen(store: store),
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SelectorRow(
                      icon: dark
                          ? Icons.dark_mode_rounded
                          : Icons.light_mode_rounded,
                      title: 'Appearance',
                      subtitle: dark ? 'Dark Theme' : 'Light Theme',
                      valueLabel: 'Switch',
                      onTap: store.toggleThemeMode,
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SelectorRow(
                      icon: Icons.waving_hand_outlined,
                      title: 'Welcome Screen',
                      subtitle: 'View onboarding & app overview',
                      valueLabel: '',
                      onTap: store.openOnboarding,
                    ),
                  ],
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
                  ],
                ),
                const SizedBox(height: 20),
                const EncryptedShieldCard(),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: store.isAuthLoading ? null : store.logout,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      side: BorderSide(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 19),
                    label: const Text(
                      'Log Out',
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
                              subtitle: 'Face ID / Fingerprint required',
                              value: sec.biometricAppLock,
                              onChanged: (bool v) =>
                                  widget.store.updateSecurity(
                                    sec.copyWith(biometricAppLock: v),
                                  ),
                            ),
                          if (matches('Biometric App Lock') &&
                              matches('Two-Step Verification'))
                            Divider(height: 1, color: c.cardBorder),
                          if (matches('Two-Step Verification'))
                            _SelectorRow(
                              icon: Icons.key_rounded,
                              title: 'Two-Step Verification',
                              subtitle: 'Additional PIN protection',
                              valueLabel: sec.twoStepVerification
                                  ? 'Enabled'
                                  : 'Off',
                              onTap: () => widget.store.updateSecurity(
                                sec.copyWith(
                                  twoStepVerification: !sec.twoStepVerification,
                                ),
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
    final CalyxColors c = context.calyx;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.cardBorder),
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
              color: c.accentSoft,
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
                color: c.surfaceElevated,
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
                      ClipOval(
                        child: store.currentUserAvatarUrl.startsWith('http')
                            ? Image.network(
                                store.currentUserAvatarUrl,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Image.asset(
                                  'assets/avatars/you.jpg',
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Image.asset(
                                store.currentUserAvatarUrl,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                              ),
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
                                final Uint8List? bytes = f.bytes;
                                if (bytes == null || bytes.isEmpty) return;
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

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
    final SecuritySettings sec = store.security;
    final bool dark = context.isDark;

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
                      'Privacy & Security',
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
                // Profile & Adaptive Appearance card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Row(
                    children: <Widget>[
                      ClipOval(
                        child: Image.asset(
                          'assets/avatars/you.jpg',
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              store.currentUser?.name ?? 'Your CalyxChat Account',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              store.currentUser != null
                                  ? '${store.currentUser!.handle} · ${store.currentUser!.email}'
                                  : 'Synced · Android, iOS, Tablets, Desktop & Web',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: store.openOnboarding,
                        child: Text(
                          'Welcome Screen',
                          style: TextStyle(
                            color: c.accent,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                const _SectionHeader(label: 'SECURITY FEATURES'),
                const SizedBox(height: 8),
                _SettingsCard(
                  children: <Widget>[
                    _SwitchRow(
                      icon: Icons.verified_user_rounded,
                      title: 'End-to-End Encrypted',
                      subtitle: 'All calls & messages are encrypted',
                      value: sec.e2eEncrypted,
                      onChanged: (bool v) =>
                          store.updateSecurity(sec.copyWith(e2eEncrypted: v)),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SelectorRow(
                      icon: Icons.timer_outlined,
                      title: 'Disappearing Messages',
                      subtitle: 'Off / 24h / 7d',
                      valueLabel: sec.disappearingMessages,
                      onTap: () => _pickOption(
                        context,
                        title: 'Disappearing Messages',
                        options: const <String>['Off', '24 Hours', '7 Days'],
                        current: sec.disappearingMessages,
                        onSelected: (String val) => store.updateSecurity(
                          sec.copyWith(disappearingMessages: val),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 6, bottom: 14),
                  child: Text(
                    'Set messages to auto-delete after viewing',
                    style: TextStyle(color: c.textMuted, fontSize: 12),
                  ),
                ),
                _SettingsCard(
                  children: <Widget>[
                    _SwitchRow(
                      icon: Icons.fingerprint_rounded,
                      title: 'Biometric App Lock',
                      subtitle: 'Face ID / Fingerprint required',
                      value: sec.biometricAppLock,
                      onChanged: (bool v) => store.updateSecurity(
                        sec.copyWith(biometricAppLock: v),
                      ),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SelectorRow(
                      icon: Icons.key_rounded,
                      title: 'Two-Step Verification',
                      subtitle: 'Additional PIN protection',
                      valueLabel: sec.twoStepVerification ? 'Enabled' : 'Off',
                      onTap: () => store.updateSecurity(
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
                    _SelectorRow(
                      icon: Icons.visibility_outlined,
                      title: 'Last Seen & Online',
                      subtitle: sec.lastSeenPrivacy,
                      valueLabel: '',
                      onTap: () => _pickOption(
                        context,
                        title: 'Last Seen & Online',
                        options: const <String>[
                          'Everyone',
                          'My Contacts',
                          'Nobody',
                        ],
                        current: sec.lastSeenPrivacy,
                        onSelected: (String val) => store.updateSecurity(
                          sec.copyWith(lastSeenPrivacy: val),
                        ),
                      ),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SwitchRow(
                      icon: Icons.check_box_rounded,
                      title: 'Read Receipts',
                      subtitle: 'Show when messages are read',
                      value: sec.readReceipts,
                      onChanged: (bool v) =>
                          store.updateSecurity(sec.copyWith(readReceipts: v)),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    _SelectorRow(
                      icon: Icons.block_rounded,
                      title: 'Blocked Contacts',
                      subtitle:
                          '${store.blockedContactsCount} contacts blocked',
                      valueLabel: '',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              '${store.blockedContactsCount} blocked contacts',
                            ),
                          ),
                        );
                      },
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

  Future<void> _pickOption(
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
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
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

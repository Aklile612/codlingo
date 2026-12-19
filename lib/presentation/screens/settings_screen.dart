import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/app_globals.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/backend_api_service.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../../providers/settings_providers.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    String message = 'Up to date with GitHub.';
    try {
      // Ask the server to re-read GitHub, then pull the results.
      await ref.read(backendApiServiceProvider).syncProfile();
    } catch (error) {
      message = BackendApiService.describeError(error);
    }
    await Future.wait([
      ref.read(authProvider.notifier).refreshProfile(),
      ref.read(questsProvider.notifier).refresh(),
      ref.read(issuePicksProvider.notifier).load(forceRefresh: true),
    ]);
    if (!mounted) return;
    setState(() => _syncing = false);
    AppGlobals.showMessage(message);
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('Sign out?', style: AppText.heading),
            content: Text(
              'Your XP and streak stay on the server. Sign back in any time to pick up where you left off.',
              style: AppText.body,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: TextButton.styleFrom(foregroundColor: AppColors.heart),
                child: const Text('Sign out'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _showDataAccess() {
    showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text('What Codlingo can see', style: AppText.heading),
            content: SingleChildScrollView(
              child: Text(
                'Codlingo signs in with GitHub and asks for two permissions.\n\n'
                'read:user lets it read your profile and contribution graph.\n\n'
                'repo lets it count work in private repositories, not only public ones. '
                'GitHub only offers this as a read-and-write permission, but Codlingo '
                'never writes: it reads events, pull requests, reviews and issues.\n\n'
                'Your token is stored encrypted on the Codlingo server and in secure '
                'storage on this phone. Signing out deletes it from the phone. To cut '
                'access completely, revoke Codlingo under GitHub Settings, Applications.',
                style: AppText.body,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => openExternal(Uri.https('github.com', '/settings/applications')),
                child: const Text('Open GitHub settings'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final settings = ref.watch(settingsProvider);
    final lastSynced = ref.watch(questsProvider.select((s) => s.lastSynced));

    final now = DateTime.now().toUtc();
    final reminderLocal =
        DateTime.utc(now.year, now.month, now.day, AppConstants.reminderHourUtc).toLocal();
    final reminderTime = DateFormat.jm().format(reminderLocal);

    return Scaffold(
      appBar: AppBar(title: Text('Settings', style: AppText.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          if (user != null)
            Panel(
              child: Row(
                children: [
                  UserAvatar(url: user.avatarUrl, name: user.name, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: AppText.heading),
                        const SizedBox(height: 2),
                        Text(
                          auth.isDemo
                              ? 'Sample data, not a real account'
                              : 'Signed in with GitHub as ${user.githubUsername}',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 28),
          const _GroupLabel('Sync'),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.sync_rounded,
                title: 'Sync with GitHub now',
                subtitle:
                    lastSynced == null
                        ? 'Codlingo also checks every time you open the app.'
                        : 'Last checked ${formatAgo(lastSynced)}',
                trailing:
                    _syncing
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                        : null,
                onTap: auth.isDemo || _syncing ? null : _syncNow,
              ),
            ],
          ),
          const SizedBox(height: 28),
          const _GroupLabel('Reminders'),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.notifications_active_rounded,
                title: 'Streak reminders',
                subtitle:
                    'Around $reminderTime your time, only on days you '
                    "haven't contributed yet.",
                trailing: Switch.adaptive(
                  value: settings.notificationsEnabled,
                  activeTrackColor: AppColors.flame,
                  onChanged:
                      auth.isDemo || settings.isUpdating
                          ? null
                          : (value) async {
                            final message = await ref
                                .read(settingsProvider.notifier)
                                .setNotifications(value);
                            AppGlobals.showMessage(message);
                          },
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const _GroupLabel('About'),
          _SettingsGroup(
            children: [
              _SettingsRow(
                icon: Icons.shield_outlined,
                title: 'What Codlingo can see',
                onTap: _showDataAccess,
              ),
              const _SettingsRow(
                icon: Icons.dns_outlined,
                title: 'Server',
                subtitle: AppConstants.apiBaseUrl,
                monoSubtitle: true,
              ),
              const _SettingsRow(
                icon: Icons.info_outline_rounded,
                title: 'Version',
                subtitle: '1.0.0',
              ),
            ],
          ),
          const SizedBox(height: 32),
          ChunkyButton.secondary(
            label: auth.isDemo ? 'Leave sample data' : 'Sign out',
            icon: Icons.logout_rounded,
            onPressed:
                auth.isDemo
                    ? () async {
                      await ref.read(authProvider.notifier).logout();
                      if (context.mounted) context.go('/login');
                    }
                    : _signOut,
          ),
        ],
      ),
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: AppText.bodyStrong.copyWith(color: AppColors.textSecondary)),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 56),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.monoSubtitle = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool monoSubtitle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.textSecondary),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.bodyStrong),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: monoSubtitle ? AppText.mono.copyWith(fontSize: 12) : AppText.caption,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ] else if (onTap != null)
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

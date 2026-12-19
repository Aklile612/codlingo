import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_globals.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/backend_api_service.dart';
import '../../data/services/notification_service.dart';
import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../../providers/settings_providers.dart';
import '../widgets/buttons.dart';
import '../widgets/common.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _syncing = false;
  bool _switching = false;

  String _timeLabel(SettingsState settings) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: settings.reminderHour, minute: settings.reminderMinute),
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );
  }

  Future<void> _toggleReminders(bool enabled) async {
    setState(() => _switching = true);
    final error = await ref.read(settingsProvider.notifier).setRemindersEnabled(enabled);
    if (!mounted) return;
    setState(() => _switching = false);
    if (error != null) {
      AppGlobals.showMessage(error);
    } else if (enabled) {
      AppGlobals.showMessage(
        "Reminders are on. You'll get one at ${_timeLabel(ref.read(settingsProvider))} "
        "on days you haven't shipped.",
      );
    }
  }

  Future<void> _pickTime(SettingsState settings) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: settings.reminderHour, minute: settings.reminderMinute),
      helpText: 'Remind me at',
    );
    if (picked == null || !mounted) return;
    await ref.read(settingsProvider.notifier).setReminderTime(picked.hour, picked.minute);
    if (!mounted) return;
    AppGlobals.showMessage('Reminders moved to ${_timeLabel(ref.read(settingsProvider))}.');
  }

  Future<void> _sendTest() async {
    final shown = await NotificationService.instance.showTest();
    if (!shown) {
      AppGlobals.showMessage(
        "Couldn't show a notification. Check that notifications are on for Codlingo "
        'in your phone settings.',
      );
    }
  }

  Future<void> _syncNow() async {
    setState(() => _syncing = true);
    // Read these before awaiting: the user can leave Settings mid-sync.
    final backend = ref.read(backendApiServiceProvider);
    final auth = ref.read(authProvider.notifier);
    final quests = ref.read(questsProvider.notifier);
    final issues = ref.read(issuePicksProvider.notifier);
    ref.invalidate(issueTrackProvider);
    var message = 'Up to date with GitHub.';
    try {
      // Ask the server to re-read GitHub, then pull the results.
      await backend.syncProfile();
    } catch (error) {
      message = BackendApiService.describeError(error);
    }
    await Future.wait([auth.refreshProfile(), quests.refresh(), issues.load(forceRefresh: true)]);
    if (!mounted) return;
    setState(() => _syncing = false);
    AppGlobals.showMessage(message);
  }

  Future<void> _signOut() async {
    final isDemo = ref.read(authProvider).isDemo;
    if (!isDemo) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => AlertDialog(
              title: const Text('Sign out?'),
              content: const Text(
                'Your XP and streak stay on the server. Reminders on this phone stop '
                'until you sign back in.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  style: TextButton.styleFrom(foregroundColor: dialogContext.colors.danger),
                  child: const Text('Sign out'),
                ),
              ],
            ),
      );
      if (confirmed != true) return;
    }
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _showDataAccess() {
    showDialog<void>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('What Codlingo can see'),
            content: const SingleChildScrollView(
              child: Text(
                'Codlingo signs in with GitHub and asks for two permissions.\n\n'
                'read:user lets it read your profile and contribution graph.\n\n'
                'repo lets it count work in private repositories too. GitHub only offers '
                'this as a read-and-write permission, but Codlingo never writes: it reads '
                'events, pull requests, reviews and issues.\n\n'
                'Your token is stored encrypted on the Codlingo server and in secure storage '
                'on this phone. Signing out deletes it from the phone. To cut access '
                'completely, revoke Codlingo in your GitHub settings under Applications.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => openExternal(Uri.https('github.com', '/settings/applications')),
                child: const Text('GitHub settings'),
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
    final c = context.colors;
    final type = context.type;
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final settings = ref.watch(settingsProvider);
    final lastSynced = ref.watch(questsProvider.select((s) => s.lastSynced));
    final remindersOn = settings.remindersEnabled && !auth.isDemo;

    final String reminderSubtitle;
    if (auth.isDemo) {
      reminderSubtitle = 'Sign in with GitHub to get reminders.';
    } else if (remindersOn) {
      reminderSubtitle = "Only on days you haven't shipped yet.";
    } else {
      reminderSubtitle = 'Get a nudge before your streak ends.';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (user != null)
            AppCard(
              child: Row(
                children: [
                  UserAvatar(url: user.avatarUrl, name: user.name, size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: type.heading),
                        const SizedBox(height: 2),
                        Text(
                          auth.isDemo
                              ? 'Sample data, not a real account'
                              : 'Signed in with GitHub as ${user.githubUsername}',
                          style: type.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 28),
          const _GroupLabel('Reminders'),
          if (remindersOn && settings.blockedBySystem) ...[
            const InfoBanner(
              message:
                  'Notifications are off for Codlingo in your phone settings, so reminders '
                  "can't appear. Turn them on under Apps, Codlingo, Notifications.",
              icon: Icons.notifications_off_outlined,
              isError: true,
            ),
            const SizedBox(height: 8),
          ],
          CardList(
            dividerIndent: 54,
            children: [
              _Row(
                icon: Icons.notifications_none_rounded,
                title: 'Streak reminders',
                subtitle: reminderSubtitle,
                onTap: auth.isDemo || _switching ? null : () => _toggleReminders(!remindersOn),
                trailing: Switch(
                  value: remindersOn,
                  onChanged: auth.isDemo || _switching ? null : _toggleReminders,
                ),
              ),
              if (remindersOn) ...[
                _Row(
                  icon: Icons.schedule_rounded,
                  title: 'Remind me at',
                  trailing: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      _timeLabel(settings),
                      style: type.bodyStrong.copyWith(color: c.accent),
                    ),
                  ),
                  onTap: () => _pickTime(settings),
                ),
                if (!settings.exactTiming)
                  _Row(
                    icon: Icons.alarm_rounded,
                    title: 'Arrive on time',
                    subtitle:
                        'Android can send reminders up to an hour late. Allow '
                        'Codlingo under "Alarms & reminders" to fix that.',
                    onTap: () => ref.read(settingsProvider.notifier).allowExactTiming(),
                  ),
                _Row(icon: Icons.send_outlined, title: 'Send a test reminder', onTap: _sendTest),
              ],
            ],
          ),
          const SizedBox(height: 28),
          const _GroupLabel('GitHub'),
          CardList(
            dividerIndent: 54,
            children: [
              _Row(
                icon: Icons.sync_rounded,
                title: 'Sync now',
                subtitle:
                    lastSynced == null
                        ? 'Codlingo also checks each time you open the app.'
                        : 'Last checked ${formatAgo(lastSynced)}',
                trailing:
                    _syncing
                        ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : null,
                onTap: auth.isDemo || _syncing ? null : _syncNow,
              ),
              _Row(
                icon: Icons.shield_outlined,
                title: 'What Codlingo can see',
                onTap: _showDataAccess,
              ),
            ],
          ),
          const SizedBox(height: 28),
          AppButton(
            label: auth.isDemo ? 'Leave sample data' : 'Sign out',
            tone: ButtonTone.secondary,
            onPressed: _signOut,
          ),
          const SizedBox(height: 20),
          Text('Codlingo 1.0.0', style: type.label, textAlign: TextAlign.center),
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
      child: Text(text, style: context.type.caption.copyWith(fontWeight: FontWeight.w600)),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final type = context.type;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: c.textSecondary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: type.bodyStrong),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: type.caption),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 12),
              trailing!,
            ] else if (onTap != null)
              Icon(Icons.chevron_right_rounded, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}

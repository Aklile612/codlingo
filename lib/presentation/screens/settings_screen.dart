import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/auth_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: AppColors.backgroundGradient,
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => context.pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // GitHub Connection
              SliverToBoxAdapter(
                child: _buildSection(
                  title: 'GitHub Connection',
                  children: [
                    _buildSettingsTile(
                      icon: Icons.code,
                      iconColor: AppColors.primary,
                      title: 'Connected Account',
                      subtitle: user != null
                          ? '@${user.githubUsername}'
                          : 'Not connected',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Connected',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    _buildSettingsTile(
                      icon: Icons.sync,
                      iconColor: AppColors.xpBlue,
                      title: 'Sync Now',
                      subtitle: 'Refresh GitHub activity data',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Syncing...')),
                        );
                      },
                    ),
                  ],
                ),
              ),

              // Notifications
              SliverToBoxAdapter(
                child: _buildSection(
                  title: 'Notifications',
                  children: [
                    _buildSettingsTile(
                      icon: Icons.notifications_rounded,
                      iconColor: AppColors.streakOrange,
                      title: 'Push Notifications',
                      subtitle: 'Streak reminders & quest updates',
                      trailing: Switch.adaptive(
                        value: true,
                        onChanged: (value) {},
                        activeColor: AppColors.primary,
                      ),
                    ),
                    _buildSettingsTile(
                      icon: Icons.access_time_rounded,
                      iconColor: AppColors.purple,
                      title: 'Reminder Time',
                      subtitle: '8:00 PM',
                      onTap: () {},
                    ),
                  ],
                ),
              ),

              // Streak Protection
              SliverToBoxAdapter(
                child: _buildSection(
                  title: 'Streak Protection',
                  children: [
                    _buildSettingsTile(
                      icon: Icons.ac_unit,
                      iconColor: AppColors.xpBlue,
                      title: 'Streak Freezes',
                      subtitle:
                          '${user?.streakFreezes ?? 0} available (max 3)',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.xpBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${user?.streakFreezes ?? 0}',
                          style: const TextStyle(
                            color: AppColors.xpBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // About
              SliverToBoxAdapter(
                child: _buildSection(
                  title: 'About',
                  children: [
                    _buildSettingsTile(
                      icon: Icons.info_outline_rounded,
                      iconColor: AppColors.textTertiary,
                      title: 'Version',
                      subtitle: '1.0.0',
                    ),
                    _buildSettingsTile(
                      icon: Icons.privacy_tip_outlined,
                      iconColor: AppColors.textTertiary,
                      title: 'Privacy Policy',
                      onTap: () {},
                    ),
                    _buildSettingsTile(
                      icon: Icons.description_outlined,
                      iconColor: AppColors.textTertiary,
                      title: 'Terms of Service',
                      onTap: () {},
                    ),
                  ],
                ),
              ),

              // Logout
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            backgroundColor: AppColors.backgroundCard,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            title: const Text('Log Out'),
                            content: const Text(
                              'Are you sure you want to log out?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text(
                                  'Cancel',
                                  style:
                                      TextStyle(color: AppColors.textTertiary),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  ref.read(authProvider.notifier).logout();
                                  context.go('/login');
                                },
                                child: const Text(
                                  'Log Out',
                                  style:
                                      TextStyle(color: AppColors.heartRed),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.heartRed,
                        side: const BorderSide(
                          color: AppColors.heartRed,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Log Out',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textTertiary,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.backgroundCard,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: children
                  .map(
                    (child) => Column(
                      children: [
                        child,
                        if (child != children.last)
                          Divider(
                            height: 1,
                            indent: 56,
                            color: AppColors.backgroundCardLight
                                .withValues(alpha: 0.5),
                          ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              trailing
            else if (onTap != null)
              Icon(
                Icons.chevron_right,
                color: AppColors.textTertiary.withValues(alpha: 0.5),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
// codelingo-70

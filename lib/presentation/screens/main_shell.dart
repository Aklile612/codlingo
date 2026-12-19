import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/auth_providers.dart';
import '../../providers/issue_providers.dart';
import '../../providers/quest_providers.dart';
import '../../providers/settings_providers.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> with WidgetsBindingObserver {
  static const _routes = ['/home', '/quests', '/leaderboard', '/profile'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Ask for notification permission once, right after the first sign-in,
      // so streak reminders work without a trip to Settings.
      final auth = ref.read(authProvider);
      if (auth.status == AuthStatus.authenticated && !auth.isDemo) {
        ref.read(settingsProvider.notifier).askOnce();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from GitHub is the moment progress changes, so re-measure.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The user may have just opened, updated or merged a pull request.
    if (ref.read(issuePicksProvider).started != null) ref.invalidate(issueTrackProvider);
    final last = ref.read(questsProvider).lastSynced;
    if (last == null || DateTime.now().difference(last) > const Duration(seconds: 45)) {
      ref.read(questsProvider.notifier).refresh();
    }
  }

  int _indexFor(String location) {
    for (var i = 0; i < _routes.length; i++) {
      if (location.startsWith(_routes[i])) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authProvider, (previous, next) {
      if (next.status == AuthStatus.unauthenticated) context.go('/login');
    });

    final index = _indexFor(GoRouterState.of(context).uri.path);
    final xpWaiting = ref.watch(questsProvider.select((s) => s.canClaim));

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Theme.of(context).dividerTheme.color!)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) {
            if (i != index) context.go(_routes[i]);
          },
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Badge(isLabelVisible: xpWaiting, child: const Icon(Icons.flag_outlined)),
              selectedIcon: Badge(isLabelVisible: xpWaiting, child: const Icon(Icons.flag_rounded)),
              label: 'Quests',
              tooltip: xpWaiting ? 'Quests, XP ready to collect' : 'Quests',
            ),
            const NavigationDestination(
              icon: Icon(Icons.leaderboard_outlined),
              selectedIcon: Icon(Icons.leaderboard_rounded),
              label: 'League',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

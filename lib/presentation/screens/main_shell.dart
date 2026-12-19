import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/auth_providers.dart';
import '../../providers/quest_providers.dart';
import '../widgets/app_nav_bar.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> with WidgetsBindingObserver {
  static const _routes = ['/home', '/quests', '/leaderboard', '/profile'];
  static const _items = [
    NavItem('Home', Icons.home_rounded, AppColors.flame),
    NavItem('Quests', Icons.flag_rounded, AppColors.xp),
    NavItem('League', Icons.emoji_events_rounded, AppColors.pullRequest),
    NavItem('Profile', Icons.person_rounded, AppColors.review),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    final quests = ref.read(questsProvider);
    final last = quests.lastSynced;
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
    final hasXpWaiting = ref.watch(questsProvider.select((s) => s.canClaim));

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: AppNavBar(
        items: _items,
        currentIndex: index,
        badgeIndex: hasXpWaiting ? 1 : null,
        onTap: (i) {
          if (i != index) context.go(_routes[i]);
        },
      ),
    );
  }
}

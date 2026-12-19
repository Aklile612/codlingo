import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/services/gamification_service.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/github_heatmap.dart';
import '../widgets/hearts_indicator.dart';
import '../widgets/octicons.dart';
import '../widgets/week_strip.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    (
      title: 'Your GitHub graph, played as a game.',
      body:
          'Commits, pull requests, reviews and fixed issues earn XP. '
          "Codlingo reads them straight from GitHub, so there's nothing to log.",
    ),
    (
      title: 'Real issues, picked for you.',
      body:
          'Open, unassigned issues from projects in the languages you write. '
          'Start one, open a PR that says "Fixes #123", and collect the XP.',
    ),
    (
      title: 'Ship every day. Keep the flame.',
      body:
          'Each day you contribute grows your streak. Skip a day and you '
          'lose a heart. Ship again and you win it back.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keySeenOnboarding, true);
    if (mounted) context.go('/login');
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 4, 8, 0),
                child: AnimatedOpacity(
                  opacity: last ? 0 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: TextButton(onPressed: last ? null : _finish, child: const Text('Skip')),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 12),
                        ExcludeSemantics(
                          child: SizedBox(height: 290, child: Center(child: _illustration(index))),
                        ),
                        const SizedBox(height: 28),
                        Text(page.title, style: AppText.display),
                        const SizedBox(height: 14),
                        Text(page.body, style: AppText.body.copyWith(fontSize: 16)),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _page ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _page ? AppColors.flame : AppColors.line,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ChunkyButton(label: last ? 'Get started' : 'Continue', onPressed: _next),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _illustration(int index) {
    switch (index) {
      case 0:
        return const _GraphIllustration();
      case 1:
        return const _IssueIllustration();
      default:
        return const _StreakIllustration();
    }
  }
}

Map<String, int> _sampleCounts(int days) {
  final now = DateTime.now();
  return {
    for (var i = 0; i < days; i++)
      GamificationService.dateKey(DateTime(now.year, now.month, now.day - i)):
          (i * 7 + i ~/ 3) % 11 < 3 ? 0 : (i * 5) % 9 + 1,
  };
}

class _GraphIllustration extends StatelessWidget {
  const _GraphIllustration();

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const StatChip(
                icon: Octicon(Octicons.flame, size: 20, color: AppColors.flame),
                value: '12',
                color: AppColors.flame,
                semanticLabel: '',
              ),
              const SizedBox(width: 18),
              const StatChip(
                icon: Icon(Icons.favorite_rounded, size: 20, color: AppColors.heart),
                value: '5',
                color: AppColors.heart,
                semanticLabel: '',
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.xp,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '+30 XP',
                  style: AppText.number.copyWith(color: AppColors.ink, fontSize: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          GitHubHeatmap(counts: _sampleCounts(140), weeks: 18, cell: 11, showSummary: false),
        ],
      ),
    );
  }
}

class _IssueIllustration extends StatelessWidget {
  const _IssueIllustration();

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.review,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('t', style: AppText.bodyStrong.copyWith(color: AppColors.ink)),
              ),
              const SizedBox(width: 10),
              Text(
                'tinyparse/tinyparse',
                style: AppText.mono.copyWith(color: AppColors.textPrimary),
              ),
              const Spacer(),
              const Octicon(Octicons.starFill, size: 14, color: AppColors.xp),
              const SizedBox(width: 4),
              Text('2.4k', style: AppText.small.copyWith(color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Tokenizer crashes on an empty string',
            style: AppText.heading.copyWith(fontSize: 19),
          ),
          const SizedBox(height: 12),
          const Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Pill('#214', color: AppColors.issue, mono: true),
              Pill('good first issue', color: AppColors.commit),
              Pill('Rust', color: AppColors.review),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Octicon(Octicons.pullRequest, size: 16, color: AppColors.pullRequest),
                const SizedBox(width: 10),
                Text(
                  'Fixes tinyparse/tinyparse#214',
                  style: AppText.mono.copyWith(color: AppColors.commit),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakIllustration extends StatelessWidget {
  const _StreakIllustration();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    // A good week: lit every day up to yesterday, today still open.
    final todayIndex = now.weekday - 1;
    final days = List.generate(7, (i) {
      return DayActivity(
        date: DateTime(monday.year, monday.month, monday.day + i),
        contributions: i < todayIndex ? 3 : 0,
        isToday: i == todayIndex,
        isFuture: i > todayIndex,
      );
    });

    return Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // The sample streak also covers all of last week.
            'Ship today to make it ${todayIndex + 8}.',
            style: AppText.title,
          ),
          const SizedBox(height: 18),
          WeekStrip(days: days, size: 36),
          const SizedBox(height: 20),
          const Divider(),
          const SizedBox(height: 16),
          const Row(
            children: [
              HeartsRow(hearts: 4, maxHearts: 5, size: 24),
              SizedBox(width: 12),
              Expanded(child: _HeartNote()),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeartNote extends StatelessWidget {
  const _HeartNote();

  @override
  Widget build(BuildContext context) {
    return Text('Ship today to win one back.', style: AppText.caption);
  }
}

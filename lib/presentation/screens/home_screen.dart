import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/auth_providers.dart';
import '../../providers/quest_providers.dart';
import '../../domain/services/gamification_service.dart';
import '../widgets/streak_flame_widget.dart';
import '../widgets/xp_progress_bar.dart';
import '../widgets/hearts_indicator.dart';
import '../widgets/quest_card.dart';
import '../widgets/stat_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final questsState = ref.watch(questsProvider);

    if (user == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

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
          child: RefreshIndicator(
            color: AppColors.primary,
            backgroundColor: AppColors.backgroundCard,
            onRefresh: () => ref.read(questsProvider.notifier).refreshQuests(),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // Top bar: Hearts + Settings
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Streak mini
                        Row(
                          children: [
                            const Text(
                              '🔥',
                              style: TextStyle(fontSize: 20),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${user.currentStreak}',
                              style: const TextStyle(
                                color: AppColors.streakOrange,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        // Hearts
                        HeartsIndicator(
                          currentHearts: user.hearts,
                          maxHearts: user.maxHearts,
                        ),
                      ],
                    ),
                  ),
                ),

                // Streak flame hero
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        StreakFlameWidget(
                          streakCount: user.currentStreak,
                          size: 80,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          GamificationService.getMotivationalMessage(
                            user.currentStreak,
                          ),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),

                // XP Progress bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 4,
                    ),
                    child: XpProgressBar(
                      currentXp: user.xp,
                      xpForNextLevel: 100,
                      level: user.level,
                    ),
                  ),
                ),

                // Today's Quests header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Today's Quests",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${questsState.completedCount}/${questsState.totalCount}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Quest cards
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final quest = questsState.quests[index];
                      return QuestCard(
                        quest: quest,
                        onComplete: () {
                          ref
                              .read(questsProvider.notifier)
                              .completeQuest(quest.id);
                        },
                      );
                    },
                    childCount: questsState.quests.length,
                  ),
                ),

                // Quick stats row
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                    child: const Text(
                      'Your Stats',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),

                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            label: 'Total XP',
                            value: '${user.xp}',
                            icon: Icons.bolt,
                            color: AppColors.xpBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: StatCard(
                            label: 'Contributions',
                            value: '${user.totalContributions}',
                            icon: Icons.code,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom padding
                const SliverToBoxAdapter(
                  child: SizedBox(height: 100),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

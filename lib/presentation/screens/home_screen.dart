import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/auth_providers.dart';
import '../../providers/quest_providers.dart';
import '../../domain/services/gamification_service.dart';
import '../widgets/quest_card.dart';
import '../widgets/github_heatmap.dart';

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
      backgroundColor: AppColors.backgroundDark,
      body: Stack(
        children: [
          // Background ambient glows
          Positioned(
            top: -50,
            right: -50,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.05),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    blurRadius: 150,
                    spreadRadius: 50,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 200,
            left: -100,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.purple.withValues(alpha: 0.03),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.purple.withValues(alpha: 0.08),
                    blurRadius: 120,
                    spreadRadius: 40,
                  ),
                ],
              ),
            ),
          ),
          
          SafeArea(
            child: RefreshIndicator(
              color: AppColors.primary,
              backgroundColor: AppColors.backgroundCard,
              onRefresh: () async {
                await ref.read(authProvider.notifier).checkAuthStatus();
                await ref.read(questsProvider.notifier).refreshQuests();
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                slivers: [
                  // App Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                      child: Row(
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            color: AppColors.primary,
                            size: 32,
                            shadows: [
                              Shadow(
                                color: AppColors.primary.withValues(alpha: 0.8),
                                blurRadius: 20,
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Codelingo',
                            style: GoogleFonts.spaceGrotesk(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.0,
                              shadows: [
                                Shadow(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.settings_outlined,
                            color: AppColors.textSecondary.withValues(alpha: 0.5),
                            size: 28,
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Tagline
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                      child: Text(
                        'Ship code. Stack streaks. Own your consistency.',
                        style: GoogleFonts.inter(
                          color: AppColors.textSecondary.withValues(alpha: 0.8),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),

                  // Hero Section
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        // Massive Streak text + Glow
                        Text(
                          '${user.currentStreak}',
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 110,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            height: 1.0,
                            letterSpacing: -4.0,
                            shadows: [
                              Shadow(
                                color: AppColors.primary.withValues(alpha: 0.7),
                                blurRadius: 40,
                              ),
                              Shadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 80,
                              ),
                            ],
                          ),
                        ),
                        // "Day Streak" Label
                        Text(
                          'DAY STREAK',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 4.0,
                            color: AppColors.primary,
                            shadows: [
                              Shadow(
                                color: AppColors.primary.withValues(alpha: 0.8),
                                blurRadius: 15,
                              ),
                            ],
                          ),
                        ),
                        
                        const SizedBox(height: 32),
                        
                        // Level & XP Glowing Ring
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            // Progress Ring
                            SizedBox(
                              width: 220,
                              height: 220,
                              child: CircularProgressIndicator(
                                value: (user.currentStreak > 0) ? (user.currentStreak % 100 == 0 ? 1.0 : (user.currentStreak % 100) / 100) : 0.0,
                                strokeWidth: 2,
                                strokeCap: StrokeCap.round,
                                color: AppColors.xpBlue,
                                backgroundColor: AppColors.backgroundCardLight.withValues(alpha: 0.3),
                              ),
                            ),
                            // Blur glow
                            Container(
                              width: 220,
                              height: 220,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.xpBlue.withValues(alpha: 0.15),
                                    blurRadius: 40,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                            ),
                            // Inner Glassmorphic Badge
                            ClipRRect(
                              borderRadius: BorderRadius.circular(100),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  width: 180,
                                  height: 180,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.black.withValues(alpha: 0.4),
                                    border: Border.all(
                                      color: AppColors.xpBlue.withValues(alpha: 0.3),
                                      width: 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        'LEVEL',
                                        style: GoogleFonts.inter(
                                          color: AppColors.textSecondary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 2.0,
                                        ),
                                      ),
                                      Text(
                                        '${user.level}',
                                        style: GoogleFonts.spaceGrotesk(
                                          color: Colors.white,
                                          fontSize: 42,
                                          fontWeight: FontWeight.w900,
                                          height: 1.1,
                                          shadows: [
                                            Shadow(
                                              color: Colors.white.withValues(alpha: 0.4),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${user.xp} XP',
                                        style: GoogleFonts.spaceGrotesk(
                                          color: AppColors.purple,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.0,
                                          shadows: [
                                            Shadow(
                                              color: AppColors.purple.withValues(alpha: 0.8),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Daily Quests header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'DAILY QUESTS',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${questsState.completedCount}/${questsState.totalCount}',
                            style: GoogleFonts.spaceGrotesk(
                              color: AppColors.primary,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              shadows: [
                                Shadow(
                                  color: AppColors.primary.withValues(alpha: 0.5),
                                  blurRadius: 8,
                                ),
                              ],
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
                          isLoadingRecommendation: questsState.isLoading,
                          onComplete: () {
                            ref.read(questsProvider.notifier).completeQuest(quest.id);
                          },
                        );
                      },
                      childCount: questsState.quests.length,
                    ),
                  ),

                  // Heatmap header & layout
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 32, bottom: 20),
                      child: GithubHeatmap(
                        totalContributions: user.totalContributions,
                        contributionDates: user.contributionDates,
                        contributionCounts: user.contributionCounts ?? const {},
                      ),
                    ),
                  ),

                  // Bottom padding for FAB
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 140),
                  ),
                ],
              ),
            ),
          ),

          // Floating Gradient Fade
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 160,
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      AppColors.backgroundDark,
                      AppColors.backgroundDark.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Floating 'Claim Today's Activity' button
          Positioned(
            bottom: 32,
            left: 20,
            right: 20,
            child: Container(
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 40,
                    spreadRadius: 5,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    blurRadius: 80,
                    spreadRadius: 20,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: ElevatedButton(
                    onPressed: () {
                      // Claim activity action
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary.withValues(alpha: 0.9),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      elevation: 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.code_rounded, 
                          size: 24,
                          color: Colors.black,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'CLAIM TODAY\'S ACTIVITY',
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// codelingo-4

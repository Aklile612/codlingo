import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/entities/quest_entity.dart';
import '../data/services/backend_api_service.dart';
import 'auth_providers.dart';

// Daily quests state
class QuestsState {
  final List<QuestEntity> quests;
  final List<QuestEntity> weeklyQuests;
  final bool isLoading;
  final DateTime lastRefreshed;
  final List<Map<String, dynamic>> recommendations;

  const QuestsState({
    this.quests = const [],
    this.weeklyQuests = const [],
    this.isLoading = false,
    required this.lastRefreshed,
    this.recommendations = const [],
  });

  int get completedCount => quests.where((q) => q.isCompleted).length;
  int get totalCount => quests.length;
  double get overallProgress =>
      totalCount > 0 ? completedCount / totalCount : 0.0;
  int get totalXpAvailable =>
      quests.fold(0, (sum, q) => sum + q.xpReward);
  int get xpEarned =>
      quests.where((q) => q.isCompleted).fold(0, (sum, q) => sum + q.xpReward);
  bool get allCompleted => completedCount == totalCount && totalCount > 0;

  QuestsState copyWith({
    List<QuestEntity>? quests,
    List<QuestEntity>? weeklyQuests,
    bool? isLoading,
    DateTime? lastRefreshed,
    List<Map<String, dynamic>>? recommendations,
  }) {
    return QuestsState(
      quests: quests ?? this.quests,
      weeklyQuests: weeklyQuests ?? this.weeklyQuests,
      isLoading: isLoading ?? this.isLoading,
      lastRefreshed: lastRefreshed ?? this.lastRefreshed,
      recommendations: recommendations ?? this.recommendations,
    );
  }
}

// Quest Notifier
class QuestNotifier extends StateNotifier<QuestsState> {
  final Ref _ref;

  QuestNotifier(this._ref)
      : super(QuestsState(lastRefreshed: DateTime.now())) {
    _loadDailyQuests();
    // Check if ALREADY authenticated at startup
    final currentAuth = _ref.read(authProvider);
    if (currentAuth.status == AuthStatus.authenticated && currentAuth.accessToken != null) {
      Future.microtask(() => _fetchBackendRecommendations());
    }

    // Listen for future auth state changes
    _ref.listen<AuthState>(authProvider, (previous, next) {
      if (previous?.status != next.status) {
        if (next.status == AuthStatus.authenticated && next.accessToken != null) {
          // Auth completed — safe to call
          _fetchBackendRecommendations();
        }
      }
    });
  }

  void _loadDailyQuests() {
    final today = DateTime.now();
    // Strip fallback actionUrls — button will only show after backend provides real URLs
    final quests = QuestEntity.generateDailyQuests(today)
        .map((q) => q.copyWith(actionUrl: null))
        .toList();
    final weeklyQuests = QuestEntity.generateWeeklyQuests(today)
        .map((q) => q.copyWith(actionUrl: null))
        .toList();
    state = state.copyWith(quests: quests, weeklyQuests: weeklyQuests, lastRefreshed: today, isLoading: true);
  }

  /// Fetch live recommendations from the backend and inject URLs into quests.
  Future<void> _fetchBackendRecommendations() async {
    state = state.copyWith(isLoading: true);
    try {
      final backendApi = _ref.read(backendApiServiceProvider);
      final recResponse = await backendApi.fetchRecommendations();
      final rawRecs = recResponse['recommendations'] as List<dynamic>? ?? [];
      final recommendations = rawRecs.cast<Map<String, dynamic>>();

      if (recommendations.isEmpty) {
        // Fallback if AI essentially returned nothing
        final fallbackQuests = state.quests.map((q) {
           if (q.type == QuestType.pullRequest) return q.copyWith(actionUrl: 'https://github.com/flutter/flutter');
           if (q.type == QuestType.issueFix) return q.copyWith(actionUrl: 'https://github.com/flutter/flutter/issues');
           return q;
        }).toList();
        state = state.copyWith(isLoading: false, quests: fallbackQuests);
        return;
      }

      // 1. Set the Issue Fix URL to a specific issue from the Top Repository
      String? issueUrl;
      for (final rec in recommendations) {
        final issuesList = rec['issues'] as List<dynamic>? ?? [];
        
        // Priority 1: Find a bug or enhancement
        for (final issue in issuesList) {
          final url = issue['url'] as String? ?? '';
          final labels = (issue['labels'] as List<dynamic>? ?? []).cast<String>();
          if (url.isNotEmpty && (labels.contains('bug') || labels.contains('enhancement') || labels.contains('good first issue'))) {
            issueUrl = url;
            break;
          }
        }
        
        // Priority 2: Take any issue if no perfect labels found
        if (issueUrl == null) {
           for (final issue in issuesList) {
             final url = issue['url'] as String? ?? '';
             if (url.isNotEmpty) {
               issueUrl = url;
               break;
             }
           }
        }
        
        if (issueUrl != null) break;
      }

      // 2. Set the Pull Request URL to a completely different Repository generically (for Feature additions)
      String? prUrl;
      if (recommendations.length > 1) {
        // Point the PR to the 2nd ranked repository so they don't do both quests on the same repo
        prUrl = recommendations[1]['repo_url'] as String?;
      } else if (recommendations.isNotEmpty) {
        // Fallback to 1st repo if only 1 was returned
        prUrl = recommendations[0]['repo_url'] as String?;
      }

      final fallbackRepoUrl = recommendations.isNotEmpty ? recommendations[0]['repo_url'] as String? : '';
      
      prUrl ??= fallbackRepoUrl;
      issueUrl ??= fallbackRepoUrl;

      // Update quest cards with the live URLs
      final updatedQuests = state.quests.map((quest) {
        if (quest.type == QuestType.pullRequest && prUrl != null && prUrl.isNotEmpty) {
          return quest.copyWith(actionUrl: prUrl);
        }
        if (quest.type == QuestType.issueFix && issueUrl != null && issueUrl.isNotEmpty) {
          return quest.copyWith(actionUrl: issueUrl);
        }
        return quest;
      }).toList();

      final updatedWeeklyQuests = state.weeklyQuests.map((quest) {
        if (quest.type == QuestType.pullRequest && prUrl != null && prUrl.isNotEmpty) {
          return quest.copyWith(actionUrl: prUrl);
        }
        if (quest.type == QuestType.issueFix && issueUrl != null && issueUrl.isNotEmpty) {
          return quest.copyWith(actionUrl: issueUrl);
        }
        return quest;
      }).toList();

      state = state.copyWith(
        quests: updatedQuests,
        weeklyQuests: updatedWeeklyQuests,
        recommendations: recommendations,
        isLoading: false,
      );

      debugPrint('✅ Backend recommendations loaded: ${recommendations.length} repos, prUrl=$prUrl, issueUrl=$issueUrl');
    } catch (e) {
      debugPrint('⚠️ Backend recommendations unavailable on init: $e');
      final forceQuests = state.quests.map((q) {
         if (q.type == QuestType.pullRequest) return q.copyWith(actionUrl: 'https://github.com/flutter/flutter');
         if (q.type == QuestType.issueFix) return q.copyWith(actionUrl: 'https://github.com/flutter/flutter/issues');
         return q;
      }).toList();
      state = state.copyWith(isLoading: false, quests: forceQuests);
    }
  }

  /// Complete a quest
  void completeQuest(String questId) {
    final updatedQuests = state.quests.map((quest) {
      if (quest.id == questId && !quest.isCompleted) {
        final completedQuest = quest.copyWith(
          isCompleted: true,
          currentCount: quest.targetCount,
          completedAt: DateTime.now(),
        );

        // Award XP
        final authNotifier = _ref.read(authProvider.notifier);
        authNotifier.updateUserStats(xpGain: quest.xpReward);

        return completedQuest;
      }
      return quest;
    }).toList();

    final updatedWeeklyQuests = state.weeklyQuests.map((quest) {
      if (quest.id == questId && !quest.isCompleted) {
        final completedQuest = quest.copyWith(
          isCompleted: true,
          currentCount: quest.targetCount,
          completedAt: DateTime.now(),
        );

        // Award XP
        final authNotifier = _ref.read(authProvider.notifier);
        authNotifier.updateUserStats(xpGain: quest.xpReward);

        return completedQuest;
      }
      return quest;
    }).toList();

    state = state.copyWith(quests: updatedQuests, weeklyQuests: updatedWeeklyQuests);
  }

  /// Update quest progress (partial completion)
  void updateQuestProgress(String questId, int newCount) {
    final updatedQuests = state.quests.map((quest) {
      if (quest.id == questId) {
        final completed = newCount >= quest.targetCount;
        return quest.copyWith(
          currentCount: newCount,
          isCompleted: completed,
          completedAt: completed ? DateTime.now() : null,
        );
      }
      return quest;
    }).toList();

    state = state.copyWith(quests: updatedQuests);
  }

  /// Refresh quests (re-check GitHub activity AND fetch backend recommendations)
  Future<void> refreshQuests() async {
    state = state.copyWith(isLoading: true);

    try {
      final user = _ref.read(currentUserProvider);
      if (user != null && user.githubUsername != 'codlingo_demo') {
        final githubApi = _ref.read(githubApiServiceProvider);

        final events = await githubApi.fetchTodayEvents(user.githubUsername);
        final weeklyEvents = await githubApi.fetchRecentEvents(
          user.githubUsername,
          daysBack: 7,
        );
        
        final commits = githubApi.countCommitsFromEvents(events);
        final prs = githubApi.countPRsFromEvents(events);
        final reviews = githubApi.countReviewsFromEvents(events);
        final issues = githubApi.countIssuesClosedFromEvents(events);

        final weeklyCommits = githubApi.countCommitsFromEvents(weeklyEvents);
        final weeklyPrs = githubApi.countPRsFromEvents(weeklyEvents);
        final weeklyReviews = githubApi.countReviewsFromEvents(weeklyEvents);
        final weeklyIssues = githubApi.countIssuesClosedFromEvents(weeklyEvents);

        // ── Fetch live recommendations from the backend ──
        List<Map<String, dynamic>> recommendations = [];
        try {
          final backendApi = _ref.read(backendApiServiceProvider);
          final recResponse = await backendApi.fetchRecommendations();
          final rawRecs = recResponse['recommendations'] as List<dynamic>? ?? [];
          recommendations = rawRecs.cast<Map<String, dynamic>>();
        } catch (e) {
          debugPrint('Backend recommendations unavailable: \$e');
        }

        // ── Inject live URLs into quest cards ──
        // Find the best PR-related and Issue-related recommendation
        String? prUrl;
        String? issueUrl;
        for (final rec in recommendations) {
          final issuesList = rec['issues'] as List<dynamic>? ?? [];
          final repoUrl = rec['repo_url'] as String? ?? '';
          for (final issue in issuesList) {
            final labels = (issue['labels'] as List<dynamic>? ?? []).cast<String>();
            final url = issue['url'] as String? ?? '';
            if (url.isEmpty) continue;

            if (prUrl == null && (labels.contains('help wanted') || labels.contains('good first issue'))) {
              prUrl = url;
            }
            if (issueUrl == null && (labels.contains('bug') || labels.contains('enhancement'))) {
              issueUrl = url;
            }
          }
          // Fallback: use the repo URL if no specific issue URL was found
          prUrl ??= repoUrl;
          issueUrl ??= repoUrl;
          if (prUrl.isNotEmpty && issueUrl.isNotEmpty) break;
        }

        final updatedQuests = state.quests.map((quest) {
          switch (quest.type) {
            case QuestType.commit:
              return quest.copyWith(
                currentCount: commits,
                isCompleted: commits >= quest.targetCount,
              );
            case QuestType.pullRequest:
              return quest.copyWith(
                currentCount: prs,
                isCompleted: prs >= quest.targetCount,
                actionUrl: prUrl ?? quest.actionUrl,
              );
            case QuestType.codeReview:
              return quest.copyWith(
                currentCount: reviews,
                isCompleted: reviews >= quest.targetCount,
              );
            case QuestType.issueFix:
              return quest.copyWith(
                currentCount: issues,
                isCompleted: issues >= quest.targetCount,
                actionUrl: issueUrl ?? quest.actionUrl,
              );
          }
        }).toList();

        final updatedWeeklyQuests = state.weeklyQuests.map((quest) {
          switch (quest.type) {
            case QuestType.commit:
              return quest.copyWith(
                currentCount: weeklyCommits,
                isCompleted: weeklyCommits >= quest.targetCount,
              );
            case QuestType.pullRequest:
              return quest.copyWith(
                currentCount: weeklyPrs,
                isCompleted: weeklyPrs >= quest.targetCount,
                actionUrl: prUrl ?? quest.actionUrl,
              );
            case QuestType.codeReview:
              return quest.copyWith(
                currentCount: weeklyReviews,
                isCompleted: weeklyReviews >= quest.targetCount,
              );
            case QuestType.issueFix:
              return quest.copyWith(
                currentCount: weeklyIssues,
                isCompleted: weeklyIssues >= quest.targetCount,
                actionUrl: issueUrl ?? quest.actionUrl,
              );
          }
        }).toList();

        state = state.copyWith(
          quests: updatedQuests,
          weeklyQuests: updatedWeeklyQuests,
          isLoading: false,
          lastRefreshed: DateTime.now(),
          recommendations: recommendations,
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      debugPrint('GITHUB REFRESH CATCH ERROR: \$e');
      state = state.copyWith(isLoading: false);
    }
  }
}

// Providers
final questsProvider =
    StateNotifierProvider<QuestNotifier, QuestsState>((ref) {
  return QuestNotifier(ref);
});

final completedQuestsCountProvider = Provider<int>((ref) {
  return ref.watch(questsProvider).completedCount;
});

final questProgressProvider = Provider<double>((ref) {
  return ref.watch(questsProvider).overallProgress;
});

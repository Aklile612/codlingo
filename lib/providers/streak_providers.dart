import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/issue_track.dart';
import '../domain/entities/quest_entity.dart';
import '../domain/services/gamification_service.dart';
import '../domain/services/reminder_planner.dart';
import 'auth_providers.dart';
import 'issue_providers.dart';
import 'quest_providers.dart';
import 'settings_providers.dart';

class StreakStatus {
  const StreakStatus({required this.counts, required this.streak, required this.activeToday});

  final Map<String, int> counts;
  final int streak;
  final bool activeToday;
}

/// The streak as of right now.
///
/// GitHub's contribution calendar can lag the quest board by a few minutes,
/// so if a daily quest already saw work today, today counts as active.
final streakStatusProvider = Provider<StreakStatus?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final daily = ref.watch(questsProvider.select((s) => s.daily));

  final now = DateTime.now();
  final todayKey = GamificationService.dateKey(now);
  final boardSawWork = daily.any((q) => q.type != QuestType.activeDays && q.currentCount > 0);
  final counts =
      boardSawWork && (user.contributionCounts[todayKey] ?? 0) == 0
          ? {...user.contributionCounts, todayKey: 1}
          : user.contributionCounts;

  return StreakStatus(
    counts: counts,
    streak: GamificationService.currentStreak(counts, now),
    activeToday: GamificationService.isActiveOn(counts, now),
  );
});

/// The reminders that should be scheduled on this phone, or null while
/// settings are still loading.
final reminderPlanProvider = Provider<List<PlannedReminder>?>((ref) {
  final auth = ref.watch(authProvider);
  final settings = ref.watch(settingsProvider);
  if (!settings.loaded) return null;
  if (auth.status != AuthStatus.authenticated || auth.isDemo || !settings.remindersEnabled) {
    return const [];
  }

  final status = ref.watch(streakStatusProvider);
  final started = ref.watch(issuePicksProvider.select((s) => s.started));
  final startedAt = ref.watch(issuePicksProvider.select((s) => s.startedAt));
  final fetched = ref.watch(issueTrackProvider).valueOrNull;
  final track = fetched != null && fetched.issueUrl == started?.url ? fetched : null;

  return ReminderPlanner.plan(
    now: DateTime.now(),
    hour: settings.reminderHour,
    minute: settings.reminderMinute,
    streak: status?.streak ?? 0,
    shippedToday: status?.activeToday ?? false,
    startedIssue: started == null ? null : '${started.repoFullName}#${started.number}',
    startedAt: startedAt,
    issueStage: track?.stage ?? FixStage.working,
    pullRequestNumber: track?.pullRequest?.number,
  );
});

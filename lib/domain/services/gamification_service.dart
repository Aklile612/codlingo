import '../entities/user_entity.dart';
import '../../core/constants/app_constants.dart';

class GamificationService {
  GamificationService._();

  /// Calculate level from total XP
  static int calculateLevel(int totalXp) {
    return (totalXp ~/ AppConstants.xpPerLevel) + 1;
  }

  /// Calculate XP needed for next level
  static int xpForNextLevel(int currentLevel) {
    return currentLevel * AppConstants.xpPerLevel;
  }

  /// Calculate XP progress within current level (0.0 to 1.0)
  static double levelProgress(int totalXp) {
    final currentLevelXp = totalXp % AppConstants.xpPerLevel;
    return currentLevelXp / AppConstants.xpPerLevel;
  }

  /// Award XP for completing a quest
  static int calculateQuestXp(String questType, int streakDays) {
    int baseXp;
    switch (questType) {
      case AppConstants.questCommit:
        baseXp = AppConstants.xpCommit;
        break;
      case AppConstants.questPullRequest:
        baseXp = AppConstants.xpPullRequest;
        break;
      case AppConstants.questCodeReview:
        baseXp = AppConstants.xpCodeReview;
        break;
      case AppConstants.questIssueFix:
        baseXp = AppConstants.xpIssueClosed;
        break;
      default:
        baseXp = AppConstants.xpCommit;
    }

    // Streak bonus: +5 XP per streak day, capped
    final streakBonus = (streakDays * AppConstants.xpStreakBonus)
        .clamp(0, AppConstants.xpStreakBonusCap);

    return baseXp + streakBonus;
  }

  /// Calculate streak from contribution dates
  static int calculateStreak(List<DateTime> contributionDates) {
    if (contributionDates.isEmpty) return 0;

    final sortedDates = contributionDates
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a)); // newest first

    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final yesterday = todayDate.subtract(const Duration(days: 1));

    // Check if the most recent contribution is today or yesterday
    if (sortedDates.first != todayDate && sortedDates.first != yesterday) {
      return 0;
    }

    int streak = 1;
    for (int i = 0; i < sortedDates.length - 1; i++) {
      final diff = sortedDates[i].difference(sortedDates[i + 1]).inDays;
      if (diff == 1) {
        streak++;
      } else {
        break;
      }
    }

    return streak;
  }

  /// Calculate longest streak from contribution dates
  static int calculateLongestStreak(List<DateTime> contributionDates) {
    if (contributionDates.isEmpty) return 0;

    final sortedDates = contributionDates
        .map((d) => DateTime(d.year, d.month, d.day))
        .toSet()
        .toList()
      ..sort();

    int longestStreak = 1;
    int currentStreak = 1;

    for (int i = 1; i < sortedDates.length; i++) {
      final diff = sortedDates[i].difference(sortedDates[i - 1]).inDays;
      if (diff == 1) {
        currentStreak++;
        if (currentStreak > longestStreak) {
          longestStreak = currentStreak;
        }
      } else if (diff > 1) {
        currentStreak = 1;
      }
    }

    return longestStreak;
  }

  /// Check if user should lose a heart (missed a day)
  static bool shouldLoseHeart(DateTime? lastActiveDate) {
    if (lastActiveDate == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastActive = DateTime(
      lastActiveDate.year,
      lastActiveDate.month,
      lastActiveDate.day,
    );
    return today.difference(lastActive).inDays > 1;
  }

  /// Apply heart loss with freeze protection
  static UserEntity applyHeartLoss(UserEntity user) {
    if (user.streakFreezes > 0) {
      return user.copyWith(
        streakFreezes: user.streakFreezes - 1,
      );
    }
    return user.copyWith(
      hearts: (user.hearts - 1).clamp(0, user.maxHearts),
      currentStreak: 0,
    );
  }

  /// Determine league tier based on XP
  static String getLeagueTier(int totalXp) {
    if (totalXp >= 5000) return AppConstants.leagueDiamond;
    if (totalXp >= 2000) return AppConstants.leagueGold;
    if (totalXp >= 500) return AppConstants.leagueSilver;
    return AppConstants.leagueBronze;
  }

  /// Get motivational message based on streak
  static String getMotivationalMessage(int streak) {
    if (streak == 0) return "Start your streak today! 🚀";
    if (streak < 3) return "You're building momentum! Keep going! 💪";
    if (streak < 7) return "Impressive! $streak days and counting! 🔥";
    if (streak < 14) return "On fire! You're a coding machine! 🌟";
    if (streak < 30) return "Legendary streak! $streak days strong! ⚡";
    if (streak < 100) return "Unstoppable! $streak day streak! 👑";
    return "GODLIKE! $streak days! You're a legend! 🏆";
  }
}
// codelingo-126

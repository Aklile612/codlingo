import '../../core/constants/app_constants.dart';

/// One day in the home screen's week strip.
class DayActivity {
  final DateTime date;
  final int contributions;
  final bool isToday;
  final bool isFuture;

  const DayActivity({
    required this.date,
    required this.contributions,
    required this.isToday,
    required this.isFuture,
  });

  bool get isActive => contributions > 0;
}

/// Pure game rules. Everything here is derived from the contribution
/// calendar, so the numbers can't drift from what GitHub shows.
class GamificationService {
  GamificationService._();

  static String dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);

  // ── Levels & leagues ─────────────────────────────────────

  static int levelFor(int xp) => (xp ~/ AppConstants.xpPerLevel) + 1;

  static String leagueTier(int xp) {
    if (xp >= AppConstants.diamondXp) return AppConstants.leagueDiamond;
    if (xp >= AppConstants.goldXp) return AppConstants.leagueGold;
    if (xp >= AppConstants.silverXp) return AppConstants.leagueSilver;
    return AppConstants.leagueBronze;
  }

  /// The next league up and the XP still needed, or null at the top.
  static ({String tier, int xpNeeded})? nextLeague(int xp) {
    if (xp < AppConstants.silverXp) {
      return (tier: AppConstants.leagueSilver, xpNeeded: AppConstants.silverXp - xp);
    }
    if (xp < AppConstants.goldXp) {
      return (tier: AppConstants.leagueGold, xpNeeded: AppConstants.goldXp - xp);
    }
    if (xp < AppConstants.diamondXp) {
      return (tier: AppConstants.leagueDiamond, xpNeeded: AppConstants.diamondXp - xp);
    }
    return null;
  }

  // ── Streaks ──────────────────────────────────────────────

  static bool isActiveOn(Map<String, int> counts, DateTime day) => (counts[dateKey(day)] ?? 0) > 0;

  /// Days in a row with at least one contribution. A streak that reached
  /// yesterday is still alive: the user has until midnight to extend it.
  static int currentStreak(Map<String, int> counts, [DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    var cursor = isActiveOn(counts, today) ? today : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (isActiveOn(counts, cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return streak;
  }

  static int longestStreak(Map<String, int> counts) {
    final days =
        counts.entries
            .where((entry) => entry.value > 0)
            .map((entry) => DateTime.tryParse(entry.key))
            .whereType<DateTime>()
            .map(_day)
            .toSet()
            .toList()
          ..sort();
    if (days.isEmpty) return 0;

    var longest = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      final gap =
          DateTime.utc(
            days[i].year,
            days[i].month,
            days[i].day,
          ).difference(DateTime.utc(days[i - 1].year, days[i - 1].month, days[i - 1].day)).inDays;
      run = gap == 1 ? run + 1 : 1;
      if (run > longest) longest = run;
    }
    return longest;
  }

  static DateTime? lastActiveDay(Map<String, int> counts) {
    DateTime? latest;
    counts.forEach((key, value) {
      if (value <= 0) return;
      final day = DateTime.tryParse(key);
      if (day != null && (latest == null || day.isAfter(latest!))) latest = day;
    });
    return latest;
  }

  /// Monday to Sunday of the current week.
  static List<DayActivity> currentWeek(Map<String, int> counts, [DateTime? now]) {
    final today = _day(now ?? DateTime.now());
    final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    return List.generate(7, (i) {
      final day = DateTime(monday.year, monday.month, monday.day + i);
      return DayActivity(
        date: day,
        contributions: counts[dateKey(day)] ?? 0,
        isToday: day == today,
        isFuture: day.isAfter(today),
      );
    });
  }

  // ── Hearts ───────────────────────────────────────────────

  /// Hearts start full on the day tracking began. Each finished day without
  /// a contribution costs one; each day you ship wins one back. Today doesn't
  /// count until it's over.
  static int computeHearts(
    Map<String, int> counts, {
    required DateTime since,
    DateTime? now,
    int maxHearts = AppConstants.maxHearts,
  }) {
    final today = _day(now ?? DateTime.now());
    var cursor = _day(since);
    var hearts = maxHearts;
    var guard = 0;
    while (cursor.isBefore(today) && guard < 3660) {
      hearts =
          isActiveOn(counts, cursor)
              ? (hearts + 1).clamp(0, maxHearts)
              : (hearts - 1).clamp(0, maxHearts);
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
      guard++;
    }
    return hearts;
  }

  // ── Copy ─────────────────────────────────────────────────

  /// The big line on the home screen.
  static String streakHeadline({required int streak, required bool activeToday}) {
    if (activeToday) {
      if (streak <= 1) return 'Day one. The streak starts here.';
      return '$streak days. Today is in the bag.';
    }
    if (streak > 0) return 'Ship today to make it ${streak + 1}.';
    return 'Ship one thing today to start a streak.';
  }
}

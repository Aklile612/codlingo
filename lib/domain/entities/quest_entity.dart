enum QuestType { commit, pullRequest, codeReview, issueFix, mergedFix, activeDays }

enum QuestPeriod { daily, weekly }

enum QuestDifficulty { easy, medium, hard }

/// One quest on the board. Progress comes from real GitHub activity, measured
/// by the backend (or, offline, by the app from the events feed).
class QuestEntity {
  /// Stable key shared with the backend, e.g. `daily_pr`.
  final String id;
  final QuestType type;
  final QuestPeriod period;
  final QuestDifficulty difficulty;
  final String title;
  final String description;
  final int xpReward;
  final int targetCount;
  final int currentCount;
  final bool isClaimed;

  const QuestEntity({
    required this.id,
    required this.type,
    required this.period,
    required this.title,
    required this.description,
    required this.xpReward,
    this.difficulty = QuestDifficulty.easy,
    this.targetCount = 1,
    this.currentCount = 0,
    this.isClaimed = false,
  });

  bool get isCompleted => currentCount >= targetCount;
  bool get isClaimable => isCompleted && !isClaimed;
  bool get isInProgress => currentCount > 0 && !isCompleted;

  double get progress => targetCount > 0 ? (currentCount / targetCount).clamp(0.0, 1.0) : 0.0;

  QuestEntity copyWith({int? currentCount, bool? isClaimed}) {
    return QuestEntity(
      id: id,
      type: type,
      period: period,
      difficulty: difficulty,
      title: title,
      description: description,
      xpReward: xpReward,
      targetCount: targetCount,
      currentCount: currentCount ?? this.currentCount,
      isClaimed: isClaimed ?? this.isClaimed,
    );
  }

  /// Parses one entry of `GET /quests`.
  factory QuestEntity.fromBackend(Map<String, dynamic> map) {
    int asInt(dynamic value, int fallback) =>
        value is num ? value.toInt() : int.tryParse('$value') ?? fallback;

    return QuestEntity(
      id: (map['key'] ?? '').toString(),
      type: QuestType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => QuestType.commit,
      ),
      period: map['period'] == 'weekly' ? QuestPeriod.weekly : QuestPeriod.daily,
      difficulty: QuestDifficulty.values.firstWhere(
        (d) => d.name == map['difficulty'],
        orElse: () => QuestDifficulty.easy,
      ),
      title: (map['title'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      xpReward: asInt(map['xp'], 0),
      targetCount: asInt(map['target'], 1),
      currentCount: asInt(map['progress'], 0),
      isClaimed: map['claimed'] == true,
    );
  }

  /// Local mirror of backend/app/services/quest_catalog.py, used when the
  /// server can't be reached and in demo mode.
  static const List<QuestEntity> catalog = [
    QuestEntity(
      id: 'daily_commit',
      type: QuestType.commit,
      period: QuestPeriod.daily,
      difficulty: QuestDifficulty.easy,
      title: 'Push a commit',
      description: 'Any commit to any repo. Small is fine.',
      xpReward: 10,
    ),
    QuestEntity(
      id: 'daily_review',
      type: QuestType.codeReview,
      period: QuestPeriod.daily,
      difficulty: QuestDifficulty.medium,
      title: 'Review a pull request',
      description: "Leave a review on someone else's PR.",
      xpReward: 20,
    ),
    QuestEntity(
      id: 'daily_pr',
      type: QuestType.pullRequest,
      period: QuestPeriod.daily,
      difficulty: QuestDifficulty.medium,
      title: 'Open a pull request',
      description: "Open a PR in any repo, yours or someone else's.",
      xpReward: 30,
    ),
    QuestEntity(
      id: 'daily_issue',
      type: QuestType.issueFix,
      period: QuestPeriod.daily,
      difficulty: QuestDifficulty.hard,
      title: 'Fix an issue',
      description: 'Open a PR whose description says "Fixes #123", or close an issue.',
      xpReward: 40,
    ),
    QuestEntity(
      id: 'weekly_active_days',
      type: QuestType.activeDays,
      period: QuestPeriod.weekly,
      difficulty: QuestDifficulty.medium,
      title: 'Ship on 5 days',
      description: 'Contribute on five different days this week.',
      xpReward: 100,
      targetCount: 5,
    ),
    QuestEntity(
      id: 'weekly_prs',
      type: QuestType.pullRequest,
      period: QuestPeriod.weekly,
      difficulty: QuestDifficulty.hard,
      title: 'Open 3 pull requests',
      description: 'Three PRs before the week resets on Monday.',
      xpReward: 120,
      targetCount: 3,
    ),
    QuestEntity(
      id: 'weekly_issues',
      type: QuestType.issueFix,
      period: QuestPeriod.weekly,
      difficulty: QuestDifficulty.hard,
      title: 'Fix 2 issues',
      description: 'Two issue fixes before the week resets on Monday.',
      xpReward: 150,
      targetCount: 2,
    ),
    QuestEntity(
      id: 'weekly_merged_fix',
      type: QuestType.mergedFix,
      period: QuestPeriod.weekly,
      difficulty: QuestDifficulty.hard,
      title: 'Get a fix merged',
      description: "Your fix for an issue in someone else's project gets merged.",
      xpReward: 200,
    ),
  ];
}

enum QuestType {
  commit,
  pullRequest,
  codeReview,
  issueFix,
}

enum QuestDifficulty {
  easy,
  medium,
  hard,
}

class QuestEntity {
  final String id;
  final QuestType type;
  final QuestDifficulty difficulty;
  final String title;
  final String description;
  final String icon;
  final int xpReward;
  final int targetCount;
  final int currentCount;
  final bool isCompleted;
  final DateTime assignedDate;
  final DateTime? completedAt;
  final String? actionUrl;

  const QuestEntity({
    required this.id,
    required this.type,
    this.difficulty = QuestDifficulty.easy,
    required this.title,
    required this.description,
    this.icon = '📝',
    this.xpReward = 10,
    this.targetCount = 1,
    this.currentCount = 0,
    this.isCompleted = false,
    required this.assignedDate,
    this.completedAt,
    this.actionUrl,
  });

  double get progress => targetCount > 0 ? (currentCount / targetCount).clamp(0.0, 1.0) : 0.0;
  bool get isInProgress => currentCount > 0 && !isCompleted;
  String get difficultyLabel => difficulty.name[0].toUpperCase() + difficulty.name.substring(1);

  QuestEntity copyWith({
    String? id,
    QuestType? type,
    QuestDifficulty? difficulty,
    String? title,
    String? description,
    String? icon,
    int? xpReward,
    int? targetCount,
    int? currentCount,
    bool? isCompleted,
    DateTime? assignedDate,
    DateTime? completedAt,
    String? actionUrl,
  }) {
    return QuestEntity(
      id: id ?? this.id,
      type: type ?? this.type,
      difficulty: difficulty ?? this.difficulty,
      title: title ?? this.title,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      xpReward: xpReward ?? this.xpReward,
      targetCount: targetCount ?? this.targetCount,
      currentCount: currentCount ?? this.currentCount,
      isCompleted: isCompleted ?? this.isCompleted,
      assignedDate: assignedDate ?? this.assignedDate,
      completedAt: completedAt ?? this.completedAt,
      actionUrl: actionUrl ?? this.actionUrl,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'difficulty': difficulty.name,
      'title': title,
      'description': description,
      'icon': icon,
      'xpReward': xpReward,
      'targetCount': targetCount,
      'currentCount': currentCount,
      'isCompleted': isCompleted,
      'assignedDate': assignedDate.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'actionUrl': actionUrl,
    };
  }

  factory QuestEntity.fromMap(Map<String, dynamic> map) {
    return QuestEntity(
      id: map['id'] ?? '',
      type: QuestType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => QuestType.commit,
      ),
      difficulty: QuestDifficulty.values.firstWhere(
        (e) => e.name == map['difficulty'],
        orElse: () => QuestDifficulty.easy,
      ),
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      icon: map['icon'] ?? '📝',
      xpReward: map['xpReward'] ?? 10,
      targetCount: map['targetCount'] ?? 1,
      currentCount: map['currentCount'] ?? 0,
      isCompleted: map['isCompleted'] ?? false,
      assignedDate: DateTime.parse(map['assignedDate'] ?? DateTime.now().toIso8601String()),
      completedAt: map['completedAt'] != null ? DateTime.parse(map['completedAt']) : null,
      actionUrl: map['actionUrl'],
    );
  }

  /// Pre-built quest templates
  static List<QuestEntity> generateDailyQuests(DateTime date) {
    return [
      QuestEntity(
        id: 'quest_commit_${date.toIso8601String()}',
        type: QuestType.commit,
        difficulty: QuestDifficulty.easy,
        title: 'Push Code',
        description: 'Make at least 1 commit to any repository',
        icon: '💻',
        xpReward: 10,
        targetCount: 1,
        assignedDate: date,
      ),
      QuestEntity(
        id: 'quest_pr_${date.toIso8601String()}',
        type: QuestType.pullRequest,
        difficulty: QuestDifficulty.medium,
        title: 'Open a Pull Request',
        description: 'Create or merge 1 Pull Request',
        icon: '🔀',
        xpReward: 25,
        targetCount: 1,
        assignedDate: date,
        actionUrl: 'https://github.com/flutter/flutter', // Fallback URL
      ),
      QuestEntity(
        id: 'quest_review_${date.toIso8601String()}',
        type: QuestType.codeReview,
        difficulty: QuestDifficulty.medium,
        title: 'Review Code',
        description: 'Comment on or review 1 Pull Request',
        icon: '👀',
        xpReward: 20,
        targetCount: 1,
        assignedDate: date,
      ),
      QuestEntity(
        id: 'quest_issue_${date.toIso8601String()}',
        type: QuestType.issueFix,
        difficulty: QuestDifficulty.hard,
        title: 'Close an Issue',
        description: 'Close or fix 1 GitHub issue',
        icon: '🐛',
        xpReward: 15,
        targetCount: 1,
        assignedDate: date,
        actionUrl: 'https://github.com/flutter/flutter/issues', // Fallback URL
      ),
    ];
  }

  static List<QuestEntity> generateWeeklyQuests(DateTime date) {
    return [
      QuestEntity(
        id: 'quest_weekly_pr_${date.toIso8601String()}',
        type: QuestType.pullRequest,
        difficulty: QuestDifficulty.hard,
        title: 'Open 5 PRs this week',
        description: 'Create or merge 5 Pull Requests in a week',
        icon: '🔀',
        xpReward: 500,
        targetCount: 5,
        assignedDate: date,
      ),
      QuestEntity(
        id: 'quest_weekly_issue_${date.toIso8601String()}',
        type: QuestType.issueFix,
        difficulty: QuestDifficulty.hard,
        title: 'Fix 3 Issues',
        description: 'Close or fix 3 GitHub issues in a week',
        icon: '🐛',
        xpReward: 300,
        targetCount: 3,
        assignedDate: date,
      ),
    ];
  }
}

class UserEntity {
  final String id;
  final String githubUsername;
  final String displayName;
  final String avatarUrl;
  final String email;
  final int xp;
  final int level;
  final int currentStreak;
  final int longestStreak;
  final int hearts;
  final int maxHearts;
  final int streakFreezes;
  final int totalContributions;
  final int totalCommits;
  final int totalPRs;
  final int totalIssues;
  final int totalReviews;
  final String leagueTier;
  final int weeklyXp;
  final DateTime? lastActiveDate;
  final DateTime createdAt;
  final List<DateTime> contributionDates;
  final Map<String, int>? contributionCounts;

  const UserEntity({
    required this.id,
    required this.githubUsername,
    this.displayName = '',
    this.avatarUrl = '',
    this.email = '',
    this.xp = 0,
    this.level = 1,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.hearts = 5,
    this.maxHearts = 5,
    this.streakFreezes = 0,
    this.totalContributions = 0,
    this.totalCommits = 0,
    this.totalPRs = 0,
    this.totalIssues = 0,
    this.totalReviews = 0,
    this.leagueTier = 'Bronze',
    this.weeklyXp = 0,
    this.lastActiveDate,
    required this.createdAt,
    this.contributionDates = const [],
    this.contributionCounts,
  });

  int get xpForCurrentLevel => xp % 100;
  int get xpNeededForNextLevel => 100;
  double get levelProgress => xpForCurrentLevel / xpNeededForNextLevel;
  bool get hasFullHearts => hearts >= maxHearts;
  bool get isStreakActive => currentStreak > 0;

  UserEntity copyWith({
    String? id,
    String? githubUsername,
    String? displayName,
    String? avatarUrl,
    String? email,
    int? xp,
    int? level,
    int? currentStreak,
    int? longestStreak,
    int? hearts,
    int? maxHearts,
    int? streakFreezes,
    int? totalContributions,
    int? totalCommits,
    int? totalPRs,
    int? totalIssues,
    int? totalReviews,
    String? leagueTier,
    int? weeklyXp,
    DateTime? lastActiveDate,
    DateTime? createdAt,
    List<DateTime>? contributionDates,
    Map<String, int>? contributionCounts,
  }) {
    return UserEntity(
      id: id ?? this.id,
      githubUsername: githubUsername ?? this.githubUsername,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      email: email ?? this.email,
      xp: xp ?? this.xp,
      level: level ?? this.level,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      hearts: hearts ?? this.hearts,
      maxHearts: maxHearts ?? this.maxHearts,
      streakFreezes: streakFreezes ?? this.streakFreezes,
      totalContributions: totalContributions ?? this.totalContributions,
      totalCommits: totalCommits ?? this.totalCommits,
      totalPRs: totalPRs ?? this.totalPRs,
      totalIssues: totalIssues ?? this.totalIssues,
      totalReviews: totalReviews ?? this.totalReviews,
      leagueTier: leagueTier ?? this.leagueTier,
      weeklyXp: weeklyXp ?? this.weeklyXp,
      lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      createdAt: createdAt ?? this.createdAt,
      contributionDates: contributionDates ?? this.contributionDates,
      contributionCounts: contributionCounts ?? this.contributionCounts,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'githubUsername': githubUsername,
      'displayName': displayName,
      'avatarUrl': avatarUrl,
      'email': email,
      'xp': xp,
      'level': level,
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      'hearts': hearts,
      'maxHearts': maxHearts,
      'streakFreezes': streakFreezes,
      'totalContributions': totalContributions,
      'totalCommits': totalCommits,
      'totalPRs': totalPRs,
      'totalIssues': totalIssues,
      'totalReviews': totalReviews,
      'leagueTier': leagueTier,
      'weeklyXp': weeklyXp,
      'lastActiveDate': lastActiveDate?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'contributionDates': contributionDates.map((d) => d.toIso8601String()).toList(),
      'contributionCounts': contributionCounts ?? {},
    };
  }

  factory UserEntity.fromMap(Map<String, dynamic> map) {
    return UserEntity(
      id: map['id'] ?? '',
      githubUsername: map['githubUsername'] ?? '',
      displayName: map['displayName'] ?? '',
      avatarUrl: map['avatarUrl'] ?? '',
      email: map['email'] ?? '',
      xp: map['xp'] ?? 0,
      level: map['level'] ?? 1,
      currentStreak: map['currentStreak'] ?? 0,
      longestStreak: map['longestStreak'] ?? 0,
      hearts: map['hearts'] ?? 5,
      maxHearts: map['maxHearts'] ?? 5,
      streakFreezes: map['streakFreezes'] ?? 0,
      totalContributions: map['totalContributions'] ?? 0,
      totalCommits: map['totalCommits'] ?? 0,
      totalPRs: map['totalPRs'] ?? 0,
      totalIssues: map['totalIssues'] ?? 0,
      totalReviews: map['totalReviews'] ?? 0,
      leagueTier: map['leagueTier'] ?? 'Bronze',
      weeklyXp: map['weeklyXp'] ?? 0,
      lastActiveDate: map['lastActiveDate'] != null
          ? DateTime.parse(map['lastActiveDate'])
          : null,
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
      contributionDates: (map['contributionDates'] as List<dynamic>?)
              ?.map((e) => DateTime.parse(e as String))
              .toList() ??
          [],
      contributionCounts: (map['contributionCounts'] as Map<String, dynamic>?)?.map(
            (key, value) => MapEntry(key, (value as num).toInt()),
          ) ??
          null,
    );
  }
}
// codelingo-13
// codelingo-32
// codelingo-38

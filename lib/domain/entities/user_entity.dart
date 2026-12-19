import '../../core/constants/app_constants.dart';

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

  /// When Codlingo started tracking this user; hearts are counted from here.
  final DateTime createdAt;

  /// Contributions per day for the last year, keyed `YYYY-MM-DD`.
  final Map<String, int> contributionCounts;

  const UserEntity({
    required this.id,
    required this.githubUsername,
    required this.createdAt,
    this.displayName = '',
    this.avatarUrl = '',
    this.email = '',
    this.xp = 0,
    this.level = 1,
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.hearts = AppConstants.maxHearts,
    this.maxHearts = AppConstants.maxHearts,
    this.streakFreezes = 0,
    this.totalContributions = 0,
    this.totalCommits = 0,
    this.totalPRs = 0,
    this.totalIssues = 0,
    this.totalReviews = 0,
    this.leagueTier = AppConstants.leagueBronze,
    this.weeklyXp = 0,
    this.lastActiveDate,
    this.contributionCounts = const {},
  });

  String get name => displayName.isNotEmpty ? displayName : githubUsername;

  int get xpIntoLevel => xp % AppConstants.xpPerLevel;
  int get xpToNextLevel => AppConstants.xpPerLevel - xpIntoLevel;
  double get levelProgress => xpIntoLevel / AppConstants.xpPerLevel;

  bool get hasFullHearts => hearts >= maxHearts;
  bool get isStreakActive => currentStreak > 0;

  UserEntity copyWith({
    String? displayName,
    String? avatarUrl,
    int? xp,
    int? level,
    int? currentStreak,
    int? longestStreak,
    int? hearts,
    int? streakFreezes,
    String? leagueTier,
    int? weeklyXp,
    DateTime? lastActiveDate,
    Map<String, int>? contributionCounts,
  }) {
    return UserEntity(
      id: id,
      githubUsername: githubUsername,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      email: email,
      xp: xp ?? this.xp,
      level: level ?? this.level,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      hearts: hearts ?? this.hearts,
      maxHearts: maxHearts,
      streakFreezes: streakFreezes ?? this.streakFreezes,
      totalContributions: totalContributions,
      totalCommits: totalCommits,
      totalPRs: totalPRs,
      totalIssues: totalIssues,
      totalReviews: totalReviews,
      leagueTier: leagueTier ?? this.leagueTier,
      weeklyXp: weeklyXp ?? this.weeklyXp,
      lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      createdAt: createdAt,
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
      'contributionCounts': contributionCounts,
    };
  }

  factory UserEntity.fromMap(Map<String, dynamic> map) {
    int asInt(dynamic value, int fallback) => value is num ? value.toInt() : fallback;

    final rawCounts = map['contributionCounts'];
    final counts = <String, int>{};
    if (rawCounts is Map) {
      rawCounts.forEach((key, value) {
        if (value is num) counts[key.toString()] = value.toInt();
      });
    }

    return UserEntity(
      id: (map['id'] ?? '').toString(),
      githubUsername: (map['githubUsername'] ?? '').toString(),
      displayName: (map['displayName'] ?? '').toString(),
      avatarUrl: (map['avatarUrl'] ?? '').toString(),
      email: (map['email'] ?? '').toString(),
      xp: asInt(map['xp'], 0),
      level: asInt(map['level'], 1),
      currentStreak: asInt(map['currentStreak'], 0),
      longestStreak: asInt(map['longestStreak'], 0),
      hearts: asInt(map['hearts'], AppConstants.maxHearts),
      maxHearts: asInt(map['maxHearts'], AppConstants.maxHearts),
      streakFreezes: asInt(map['streakFreezes'], 0),
      totalContributions: asInt(map['totalContributions'], 0),
      totalCommits: asInt(map['totalCommits'], 0),
      totalPRs: asInt(map['totalPRs'], 0),
      totalIssues: asInt(map['totalIssues'], 0),
      totalReviews: asInt(map['totalReviews'], 0),
      leagueTier: (map['leagueTier'] ?? AppConstants.leagueBronze).toString(),
      weeklyXp: asInt(map['weeklyXp'], 0),
      lastActiveDate: DateTime.tryParse('${map['lastActiveDate']}'),
      createdAt: DateTime.tryParse('${map['createdAt']}') ?? DateTime.now(),
      contributionCounts: counts,
    );
  }
}

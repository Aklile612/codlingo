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
  final int totalContributions;
  final int totalCommits;
  final int totalPRs;
  final int totalIssues;
  final int totalReviews;
  final int weeklyXp;
  final DateTime? lastActiveDate;

  /// Contributions per day for the last year, keyed `YYYY-MM-DD`.
  final Map<String, int> contributionCounts;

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
    this.totalContributions = 0,
    this.totalCommits = 0,
    this.totalPRs = 0,
    this.totalIssues = 0,
    this.totalReviews = 0,
    this.weeklyXp = 0,
    this.lastActiveDate,
    this.contributionCounts = const {},
  });

  String get name => displayName.isNotEmpty ? displayName : githubUsername;

  int get xpIntoLevel => xp % AppConstants.xpPerLevel;
  int get xpToNextLevel => AppConstants.xpPerLevel - xpIntoLevel;
  double get levelProgress => xpIntoLevel / AppConstants.xpPerLevel;

  UserEntity copyWith({int? xp, int? level, int? weeklyXp}) {
    return UserEntity(
      id: id,
      githubUsername: githubUsername,
      displayName: displayName,
      avatarUrl: avatarUrl,
      email: email,
      xp: xp ?? this.xp,
      level: level ?? this.level,
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      totalContributions: totalContributions,
      totalCommits: totalCommits,
      totalPRs: totalPRs,
      totalIssues: totalIssues,
      totalReviews: totalReviews,
      weeklyXp: weeklyXp ?? this.weeklyXp,
      lastActiveDate: lastActiveDate,
      contributionCounts: contributionCounts,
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
      'totalContributions': totalContributions,
      'totalCommits': totalCommits,
      'totalPRs': totalPRs,
      'totalIssues': totalIssues,
      'totalReviews': totalReviews,
      'weeklyXp': weeklyXp,
      'lastActiveDate': lastActiveDate?.toIso8601String(),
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
      totalContributions: asInt(map['totalContributions'], 0),
      totalCommits: asInt(map['totalCommits'], 0),
      totalPRs: asInt(map['totalPRs'], 0),
      totalIssues: asInt(map['totalIssues'], 0),
      totalReviews: asInt(map['totalReviews'], 0),
      weeklyXp: asInt(map['weeklyXp'], 0),
      lastActiveDate: DateTime.tryParse('${map['lastActiveDate']}'),
      contributionCounts: counts,
    );
  }
}

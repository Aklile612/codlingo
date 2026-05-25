class LeagueEntryEntity {
  final String userId;
  final String username;
  final String avatarUrl;
  final int weeklyXp;
  final int rank;
  final String leagueTier;
  final int currentStreak;

  const LeagueEntryEntity({
    required this.userId,
    required this.username,
    this.avatarUrl = '',
    this.weeklyXp = 0,
    this.rank = 0,
    this.leagueTier = 'Bronze',
    this.currentStreak = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'username': username,
      'avatarUrl': avatarUrl,
      'weeklyXp': weeklyXp,
      'rank': rank,
      'leagueTier': leagueTier,
      'currentStreak': currentStreak,
    };
  }

  factory LeagueEntryEntity.fromMap(Map<String, dynamic> map) {
    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    return LeagueEntryEntity(
      userId: (map['userId'] ?? map['user_id'] ?? '').toString(),
      username: (map['username'] ?? map['github_username'] ?? '').toString(),
      avatarUrl: (map['avatarUrl'] ?? map['avatar_url'] ?? '').toString(),
      weeklyXp: parseInt(map['weeklyXp'] ?? map['weekly_xp'] ?? map['xp']),
      rank: parseInt(map['rank']),
      leagueTier: (map['leagueTier'] ?? map['league_tier'] ?? 'Bronze')
          .toString(),
      currentStreak: parseInt(map['currentStreak'] ?? map['current_streak']),
    );
  }
}
// codelingo-161

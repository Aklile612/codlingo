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
    return LeagueEntryEntity(
      userId: map['userId'] ?? '',
      username: map['username'] ?? '',
      avatarUrl: map['avatarUrl'] ?? '',
      weeklyXp: map['weeklyXp'] ?? 0,
      rank: map['rank'] ?? 0,
      leagueTier: map['leagueTier'] ?? 'Bronze',
      currentStreak: map['currentStreak'] ?? 0,
    );
  }
}

import 'package:codlingo/domain/entities/issue_pick.dart';
import 'package:codlingo/domain/entities/quest_entity.dart';
import 'package:codlingo/domain/services/gamification_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, int> _days(DateTime today, List<int> daysAgo) => {
  for (final n in daysAgo)
    GamificationService.dateKey(DateTime(today.year, today.month, today.day - n)): 2,
};

void main() {
  final today = DateTime(2026, 3, 18, 15); // a Wednesday afternoon

  group('streaks', () {
    test('count back from today when today is active', () {
      final counts = _days(today, [0, 1, 2, 5]);
      expect(GamificationService.currentStreak(counts, today), 3);
    });

    test('stay alive until midnight if yesterday was active', () {
      final counts = _days(today, [1, 2, 3]);
      expect(GamificationService.currentStreak(counts, today), 3);
    });

    test('break after a full missed day', () {
      final counts = _days(today, [2, 3, 4]);
      expect(GamificationService.currentStreak(counts, today), 0);
    });

    test('longest streak finds the best run', () {
      final counts = _days(today, [0, 1, 4, 5, 6, 7, 10]);
      expect(GamificationService.longestStreak(counts), 4);
    });

    test('headline matches the state of the day', () {
      expect(
        GamificationService.streakHeadline(streak: 4, activeToday: false),
        'Ship today to make it 5.',
      );
      expect(
        GamificationService.streakHeadline(streak: 0, activeToday: false),
        'Ship one thing today to start a streak.',
      );
    });
  });

  group('week strip', () {
    test('runs Monday to Sunday and marks today', () {
      final week = GamificationService.currentWeek(_days(today, [0, 2]), today);
      expect(week.length, 7);
      expect(week.first.date.weekday, DateTime.monday);
      expect(week[2].isToday, isTrue);
      expect(week[2].isActive, isTrue);
      expect(week[0].isActive, isTrue); // Monday, two days ago
      expect(week[3].isFuture, isTrue);
    });
  });

  group('hearts', () {
    test('lose one per missed day and win one back per active day', () {
      final since = DateTime(today.year, today.month, today.day - 4);
      // Days since start: 4 ago missed, 3 missed, 2 active, 1 missed.
      final counts = _days(today, [2]);
      final hearts = GamificationService.computeHearts(counts, since: since, now: today);
      expect(hearts, 5 - 1 - 1 + 1 - 1);
    });

    test('never go below zero or above the max', () {
      final since = DateTime(today.year, today.month, today.day - 30);
      expect(GamificationService.computeHearts({}, since: since, now: today), 0);
      final allActive = _days(today, List.generate(31, (i) => i));
      expect(GamificationService.computeHearts(allActive, since: since, now: today), 5);
    });

    test('today does not count until it is over', () {
      expect(GamificationService.computeHearts({}, since: today, now: today), 5);
    });
  });

  group('levels and leagues', () {
    test('a level is 100 XP', () {
      expect(GamificationService.levelFor(0), 1);
      expect(GamificationService.levelFor(99), 1);
      expect(GamificationService.levelFor(100), 2);
    });

    test('next league reports the XP still needed', () {
      expect(GamificationService.leagueTier(499), 'Bronze');
      expect(GamificationService.leagueTier(500), 'Silver');
      expect(GamificationService.nextLeague(1500)?.tier, 'Gold');
      expect(GamificationService.nextLeague(1500)?.xpNeeded, 500);
      expect(GamificationService.nextLeague(5000), isNull);
    });
  });

  group('quests from the server', () {
    test('parse the board format', () {
      final quest = QuestEntity.fromBackend({
        'key': 'weekly_prs',
        'period': 'weekly',
        'type': 'pullRequest',
        'title': 'Open 3 pull requests',
        'description': '',
        'xp': 120,
        'target': 3,
        'progress': 3,
        'completed': true,
        'claimed': false,
        'difficulty': 'hard',
      });
      expect(quest.type, QuestType.pullRequest);
      expect(quest.period, QuestPeriod.weekly);
      expect(quest.isClaimable, isTrue);
      expect(quest.copyWith(isClaimed: true).isClaimable, isFalse);
    });

    test('the local catalog matches the server keys', () {
      expect(
        QuestEntity.catalog.map((q) => q.id),
        containsAll(<String>['daily_commit', 'daily_pr', 'daily_issue', 'weekly_issues']),
      );
    });
  });

  group('issue picks', () {
    Map<String, dynamic> repo(String name, List<int> numbers) => {
      'repo_full_name': name,
      'repo_url': 'https://github.com/$name',
      'repo_stars': 10,
      'match_reason': 'Written in Dart',
      'issues': [
        for (final n in numbers)
          {
            'issue_number': n,
            'title': 'Issue $n',
            'url': 'https://github.com/$name/issues/$n',
            'labels': ['good first issue'],
          },
      ],
    };

    test('alternate between repos so Skip moves to a new project', () {
      final picks = IssuePick.fromRecommendations([
        repo('a/one', [1, 2]),
        repo('b/two', [7]),
      ]);
      expect(picks.map((p) => '${p.repoFullName}#${p.number}'), ['a/one#1', 'b/two#7', 'a/one#2']);
    });

    test('carry the line that links a PR to the issue', () {
      final pick =
          IssuePick.fromRecommendations([
            repo('a/one', [5]),
          ]).single;
      expect(pick.closingLine, 'Fixes a/one#5');
      expect(pick.owner, 'a');
      expect(IssuePick.fromJson(pick.toJson()).url, pick.url);
    });
  });
}

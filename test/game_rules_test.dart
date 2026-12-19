import 'package:codlingo/domain/entities/issue_pick.dart';
import 'package:codlingo/domain/entities/quest_entity.dart';
import 'package:codlingo/domain/services/gamification_service.dart';
import 'package:codlingo/domain/services/reminder_planner.dart';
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

  group('levels', () {
    test('a level is 100 XP', () {
      expect(GamificationService.levelFor(0), 1);
      expect(GamificationService.levelFor(99), 1);
      expect(GamificationService.levelFor(100), 2);
    });
  });

  group('reminders', () {
    List<PlannedReminder> plan({
      DateTime? now,
      int hour = 20,
      int streak = 4,
      bool shippedToday = false,
      String? startedIssue,
      DateTime? startedAt,
    }) => ReminderPlanner.plan(
      now: now ?? today,
      hour: hour,
      minute: 0,
      streak: streak,
      shippedToday: shippedToday,
      startedIssue: startedIssue,
      startedAt: startedAt,
    );

    test("remind tonight about the streak when nothing's shipped yet", () {
      final first = plan().first;
      expect(first.id, ReminderPlanner.streakBaseId);
      expect(first.at, DateTime(2026, 3, 18, 20));
      expect(first.title, 'Your 4-day streak ends at midnight');
    });

    test('skip tonight once the user has shipped', () {
      final reminders = plan(shippedToday: true);
      expect(reminders.any((r) => r.id == ReminderPlanner.streakBaseId), isFalse);
      expect(reminders.first.at, DateTime(2026, 3, 19, 20));
      expect(reminders.first.title, 'Keep your 4-day streak going');
    });

    test('skip tonight if the reminder time has passed', () {
      final reminders = plan(hour: 9);
      expect(reminders.first.at, DateTime(2026, 3, 19, 9));
    });

    test('cover the next two weeks with ids the app can cancel', () {
      final reminders = plan();
      expect(reminders.length, ReminderPlanner.daysAhead);
      expect(reminders.last.at, DateTime(2026, 3, 31, 20));
      expect(ReminderPlanner.allIds, containsAll(reminders.map((r) => r.id)));
    });

    test('nudge about a started issue at noon the next day', () {
      final nudge = plan(
        startedIssue: 'a/one#5',
        startedAt: today,
      ).singleWhere((r) => r.id == ReminderPlanner.issueNudgeId);
      expect(nudge.at, DateTime(2026, 3, 19, 12));
      expect(nudge.body, contains('Fixes a/one#5'));
      expect(ReminderPlanner.allIds, contains(nudge.id));
    });

    test('move an overdue issue nudge to tomorrow', () {
      final nudge = plan(
        startedIssue: 'a/one#5',
        startedAt: DateTime(2026, 3, 10, 9),
      ).singleWhere((r) => r.id == ReminderPlanner.issueNudgeId);
      expect(nudge.at, DateTime(2026, 3, 19, 12));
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

import 'package:codlingo/domain/entities/issue_track.dart';
import 'package:codlingo/domain/entities/quest_entity.dart';
import 'package:codlingo/domain/services/reminder_planner.dart';
import 'package:flutter_test/flutter_test.dart';

const issueUrl = 'https://github.com/acme/widgets/issues/7';

Map<String, dynamic> pr(
  int number, {
  String author = 'octo',
  String state = 'OPEN',
  bool merged = false,
  bool draft = false,
  String? review,
}) => {
  '__typename': 'PullRequest',
  'number': number,
  'url': 'https://github.com/acme/widgets/pull/$number',
  'state': state,
  'merged': merged,
  'isDraft': draft,
  'reviewDecision': review,
  'author': {'login': author},
};

/// The `issue` object GitHub returns for fetchIssueTrack's query.
Map<String, dynamic> issue({
  String state = 'OPEN',
  List<Map<String, dynamic>> crossReferenced = const [],
  List<Map<String, dynamic>> connected = const [],
  List<String> assignees = const [],
}) => {
  'state': state,
  'assignees': {
    'nodes': [
      for (final login in assignees) {'login': login},
    ],
  },
  'timelineItems': {
    'nodes': [
      for (final source in crossReferenced)
        {'__typename': 'CrossReferencedEvent', 'source': source},
      for (final subject in connected) {'__typename': 'ConnectedEvent', 'subject': subject},
      // An issue that mentions this one isn't a fix.
      {
        '__typename': 'CrossReferencedEvent',
        'source': {'__typename': 'Issue'},
      },
    ],
  },
};

IssueTrack track(Map<String, dynamic> raw, {String username = 'octo'}) =>
    IssueTrack.fromGraphQL(issueUrl: issueUrl, issue: raw, username: username);

void main() {
  group('fix tracker', () {
    test('no pull request yet means still working', () {
      final t = track(issue());
      expect(t.stage, FixStage.working);
      expect(t.pullRequest, isNull);
      expect(t.stepsDone, 1);
    });

    test("someone else's pull request doesn't count as yours", () {
      final t = track(issue(crossReferenced: [pr(3, author: 'someone')]));
      expect(t.stage, FixStage.working);
    });

    test('an open pull request is waiting for review', () {
      final t = track(issue(crossReferenced: [pr(12)]));
      expect(t.stage, FixStage.inReview);
      expect(t.pullRequest!.number, 12);
      expect(t.stepsDone, 2);
    });

    test('matches the username without caring about case', () {
      expect(track(issue(crossReferenced: [pr(12, author: 'Octo')])).stage, FixStage.inReview);
    });

    test('a manually linked pull request counts too', () {
      expect(track(issue(connected: [pr(12)])).stage, FixStage.inReview);
    });

    test('drafts, requested changes and approvals each have a stage', () {
      expect(track(issue(crossReferenced: [pr(12, draft: true)])).stage, FixStage.draft);
      final changes = track(issue(crossReferenced: [pr(12, review: 'CHANGES_REQUESTED')]));
      expect(changes.stage, FixStage.changesRequested);
      expect(changes.stepsDone, 3);
      expect(track(issue(crossReferenced: [pr(12, review: 'APPROVED')])).stage, FixStage.approved);
    });

    test('a merged pull request wins over a newer open one', () {
      final t = track(
        issue(state: 'CLOSED', crossReferenced: [pr(12, state: 'MERGED', merged: true), pr(15)]),
      );
      expect(t.stage, FixStage.merged);
      expect(t.pullRequest!.number, 12);
      expect(t.stepsDone, 4);
    });

    test('a closed pull request on an open issue can be retried', () {
      final t = track(issue(crossReferenced: [pr(12, state: 'CLOSED')]));
      expect(t.stage, FixStage.prClosed);
    });

    test('an issue closed without your fix is off the list', () {
      expect(track(issue(state: 'CLOSED')).stage, FixStage.closedByOthers);
      final t = track(issue(state: 'CLOSED', crossReferenced: [pr(12, state: 'CLOSED')]));
      expect(t.stage, FixStage.closedByOthers);
      expect(t.pullRequest, isNull);
    });

    test('warns when someone else is assigned before you open a pull request', () {
      expect(track(issue(assignees: ['someone'])).assignedToSomeoneElse, isTrue);
      expect(track(issue(assignees: ['octo'])).assignedToSomeoneElse, isFalse);
      expect(
        track(issue(assignees: ['someone'], crossReferenced: [pr(12)])).assignedToSomeoneElse,
        isFalse,
      );
    });

    test('copes with missing or odd fields', () {
      expect(track(<String, dynamic>{}).stage, FixStage.working);
      expect(
        track({
          'timelineItems': {
            'nodes': [
              'junk',
              {'source': null},
            ],
          },
        }).stage,
        FixStage.working,
      );
    });
  });

  group('issue reminders follow the fix', () {
    final now = DateTime(2026, 12, 19, 9);

    PlannedReminder? nudge(FixStage stage, {int? pr}) {
      final plan = ReminderPlanner.plan(
        now: now,
        hour: 20,
        minute: 0,
        streak: 3,
        shippedToday: true,
        startedIssue: 'acme/widgets#7',
        startedAt: now,
        issueStage: stage,
        pullRequestNumber: pr,
      );
      return plan.where((r) => r.id == ReminderPlanner.issueNudgeId).firstOrNull;
    }

    test('nudge to open a pull request while there is none', () {
      expect(nudge(FixStage.working)!.title, 'Still working on acme/widgets#7?');
    });

    test('nudge about a draft or requested changes, naming the pull request', () {
      expect(nudge(FixStage.draft, pr: 12)!.body, contains('pull request #12'));
      final changes = nudge(FixStage.changesRequested, pr: 12)!;
      expect(changes.title, 'A reviewer asked for changes');
      expect(changes.body, contains('#12'));
    });

    test("stay quiet while it's someone else's move or the issue is done", () {
      for (final stage in [
        FixStage.inReview,
        FixStage.approved,
        FixStage.merged,
        FixStage.prClosed,
        FixStage.closedByOthers,
      ]) {
        expect(nudge(stage, pr: 12), isNull, reason: stage.name);
      }
    });
  });

  group('merged fix quest', () {
    test('parses from the board and exists in the local catalog', () {
      final quest = QuestEntity.fromBackend({
        'key': 'weekly_merged_fix',
        'period': 'weekly',
        'type': 'mergedFix',
        'title': 'Get a fix merged',
        'xp': 200,
        'target': 1,
        'progress': 1,
        'claimed': false,
      });
      expect(quest.type, QuestType.mergedFix);
      expect(quest.isClaimable, isTrue);
      expect(QuestEntity.catalog.map((q) => q.id), contains('weekly_merged_fix'));
    });
  });
}

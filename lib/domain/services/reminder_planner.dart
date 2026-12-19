import '../entities/issue_track.dart';

/// One local notification to schedule.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.route,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;

  /// Screen to open when the notification is tapped.
  final String route;

  @override
  bool operator ==(Object other) =>
      other is PlannedReminder &&
      other.id == id &&
      other.at == at &&
      other.title == title &&
      other.body == body &&
      other.route == route;

  @override
  int get hashCode => Object.hash(id, at, title, body, route);

  @override
  String toString() => 'PlannedReminder($id, $at, $title)';
}

/// Decides which reminders to schedule on the phone.
///
/// The app re-plans every time it learns something new (opened, synced,
/// issue started), so today's reminder disappears as soon as the user has
/// shipped, and the next two weeks stay covered even if the app isn't opened.
class ReminderPlanner {
  ReminderPlanner._();

  static const streakBaseId = 100;
  static const daysAhead = 14;
  static const issueNudgeId = 300;
  static const testId = 900;

  /// Every id this planner can use, so stale reminders can be cancelled.
  static List<int> get allIds => [
    for (var d = 0; d < daysAhead; d++) streakBaseId + d,
    issueNudgeId,
  ];

  static List<PlannedReminder> plan({
    required DateTime now,
    required int hour,
    required int minute,
    required int streak,
    required bool shippedToday,
    String? startedIssue,
    DateTime? startedAt,
    FixStage issueStage = FixStage.working,
    int? pullRequestNumber,
  }) {
    final reminders = <PlannedReminder>[];

    for (var d = 0; d < daysAhead; d++) {
      final at = DateTime(now.year, now.month, now.day + d, hour, minute);
      if (d == 0) {
        if (shippedToday || !at.isAfter(now)) continue;
        reminders.add(
          PlannedReminder(
            id: streakBaseId,
            at: at,
            title:
                streak > 0
                    ? 'Your $streak-day streak ends at midnight'
                    : 'Nothing shipped yet today',
            body:
                streak > 0
                    ? 'Push a commit, open a pull request or review one to keep it going.'
                    : 'One small commit starts a new streak.',
            route: '/home',
          ),
        );
      } else if (d == 1 && shippedToday && streak > 0) {
        // Today is done, so tomorrow the streak is alive and at stake.
        reminders.add(
          PlannedReminder(
            id: streakBaseId + d,
            at: at,
            title: 'Keep your $streak-day streak going',
            body: "If you haven't shipped yet today, one commit keeps it alive.",
            route: '/home',
          ),
        );
      } else {
        // We can't know yet whether these days will already have activity,
        // so the wording works either way.
        reminders.add(
          PlannedReminder(
            id: streakBaseId + d,
            at: at,
            title: 'Have you shipped today?',
            body: 'A commit, a pull request or a review keeps your streak alive.',
            route: '/home',
          ),
        );
      }
    }

    final nudge =
        startedIssue == null ? null : _issueNudge(startedIssue, issueStage, pullRequestNumber);
    if (nudge != null) {
      final since = startedAt ?? now;
      var at = DateTime(since.year, since.month, since.day + 1, 12);
      if (!at.isAfter(now.add(const Duration(minutes: 30)))) {
        at = DateTime(now.year, now.month, now.day + 1, 12);
      }
      reminders.add(
        PlannedReminder(
          id: issueNudgeId,
          at: at,
          title: nudge.title,
          body: nudge.body,
          route: '/home',
        ),
      );
    }

    return reminders;
  }

  /// What to say about the started issue, or null when the next move is
  /// someone else's (a review, a merge) or the issue is done.
  static ({String title, String body})? _issueNudge(String issue, FixStage stage, int? pr) {
    final number = pr == null ? 'your pull request' : 'pull request #$pr';
    switch (stage) {
      case FixStage.working:
        return (
          title: 'Still working on $issue?',
          body: 'Open a pull request with "Fixes $issue" in the description to finish it.',
        );
      case FixStage.draft:
        return (
          title: 'Your fix for $issue is still a draft',
          body: 'Mark $number ready for review when the fix is done.',
        );
      case FixStage.changesRequested:
        return (
          title: 'A reviewer asked for changes',
          body: 'Update $number for $issue to keep it moving.',
        );
      case FixStage.inReview:
      case FixStage.approved:
      case FixStage.merged:
      case FixStage.prClosed:
      case FixStage.closedByOthers:
        return null;
    }
  }
}

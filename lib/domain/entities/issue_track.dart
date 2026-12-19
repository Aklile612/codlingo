/// Where the user's fix for a started issue stands on GitHub.
enum FixStage {
  /// No pull request of yours mentions the issue yet.
  working,

  /// Your pull request is still a draft.
  draft,

  /// Your pull request is open and waiting for a review.
  inReview,

  /// A reviewer asked for changes.
  changesRequested,

  /// A reviewer approved it; a maintainer can merge it.
  approved,

  /// Merged. The issue is fixed.
  merged,

  /// Your pull request was closed without being merged.
  prClosed,

  /// The issue was closed, and not by a pull request of yours.
  closedByOthers,
}

/// One of the user's pull requests that mentions or links the issue.
class LinkedPullRequest {
  const LinkedPullRequest({
    required this.number,
    required this.url,
    required this.state,
    this.isDraft = false,
    this.reviewDecision,
  });

  final int number;
  final String url;

  /// GitHub's PullRequestState: OPEN, CLOSED or MERGED.
  final String state;
  final bool isDraft;

  /// GitHub's PullRequestReviewDecision: APPROVED, CHANGES_REQUESTED,
  /// REVIEW_REQUIRED, or null when the repo doesn't require reviews.
  final String? reviewDecision;

  bool get isMerged => state == 'MERGED';
  bool get isOpen => state == 'OPEN';

  static LinkedPullRequest? fromNode(Object? node) {
    if (node is! Map || node['__typename'] != 'PullRequest') return null;
    final number = node['number'];
    final url = node['url'];
    if (number is! num || url is! String) return null;
    final merged = node['merged'] == true;
    return LinkedPullRequest(
      number: number.toInt(),
      url: url,
      state: merged ? 'MERGED' : '${node['state'] ?? 'OPEN'}',
      isDraft: node['isDraft'] == true,
      reviewDecision: node['reviewDecision'] as String?,
    );
  }
}

/// The started issue as GitHub sees it right now.
class IssueTrack {
  const IssueTrack({
    required this.issueUrl,
    required this.stage,
    this.pullRequest,
    this.assignedToSomeoneElse = false,
  });

  /// The issue this describes, so a stale result for an issue the user has
  /// since dropped is never shown for the next one.
  final String issueUrl;
  final FixStage stage;

  /// The user's pull request that the stage is about, if there is one.
  final LinkedPullRequest? pullRequest;

  /// Someone else was assigned while the user has no pull request yet.
  final bool assignedToSomeoneElse;

  /// Steps done on the way to a merged fix: started, PR opened, reviewed,
  /// merged.
  int get stepsDone {
    switch (stage) {
      case FixStage.working:
      case FixStage.closedByOthers:
        return 1;
      case FixStage.draft:
      case FixStage.inReview:
      case FixStage.prClosed:
        return 2;
      case FixStage.changesRequested:
      case FixStage.approved:
        return 3;
      case FixStage.merged:
        return 4;
    }
  }

  /// Reads the `issue` object of [GitHubApiService.fetchIssueTrack]'s query.
  ///
  /// Of the user's pull requests that mention the issue, a merged one wins,
  /// then an open one, then the newest closed one.
  factory IssueTrack.fromGraphQL({
    required String issueUrl,
    required Map<String, dynamic> issue,
    required String username,
  }) {
    bool isMine(Object? author) =>
        author is Map && '${author['login']}'.toLowerCase() == username.toLowerCase();

    final mine = <String, LinkedPullRequest>{};
    final timeline = issue['timelineItems'];
    final nodes = timeline is Map ? timeline['nodes'] : null;
    for (final node in nodes is List ? nodes : const []) {
      if (node is! Map) continue;
      final subject = node['source'] ?? node['subject'];
      if (subject is! Map || !isMine(subject['author'])) continue;
      final pr = LinkedPullRequest.fromNode(subject);
      if (pr != null) mine[pr.url] = pr;
    }

    final prs = mine.values.toList()..sort((a, b) => b.number.compareTo(a.number));
    final pr =
        prs.where((p) => p.isMerged).firstOrNull ??
        prs.where((p) => p.isOpen).firstOrNull ??
        prs.firstOrNull;
    final issueClosed = issue['state'] == 'CLOSED';

    final FixStage stage;
    if (pr == null) {
      stage = issueClosed ? FixStage.closedByOthers : FixStage.working;
    } else if (pr.isMerged) {
      stage = FixStage.merged;
    } else if (!pr.isOpen) {
      stage = issueClosed ? FixStage.closedByOthers : FixStage.prClosed;
    } else if (pr.isDraft) {
      stage = FixStage.draft;
    } else if (pr.reviewDecision == 'CHANGES_REQUESTED') {
      stage = FixStage.changesRequested;
    } else if (pr.reviewDecision == 'APPROVED') {
      stage = FixStage.approved;
    } else {
      stage = FixStage.inReview;
    }

    final assignees = issue['assignees'];
    final assigneeNodes = assignees is Map ? assignees['nodes'] : null;
    final logins = [
      for (final node in assigneeNodes is List ? assigneeNodes : const [])
        if (node is Map) '${node['login']}'.toLowerCase(),
    ];

    return IssueTrack(
      issueUrl: issueUrl,
      stage: stage,
      pullRequest: stage == FixStage.closedByOthers ? null : pr,
      assignedToSomeoneElse:
          stage == FixStage.working &&
          logins.isNotEmpty &&
          !logins.contains(username.toLowerCase()),
    );
  }
}

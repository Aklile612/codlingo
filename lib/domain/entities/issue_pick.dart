/// An open issue the recommendation engine picked for this user: a bug,
/// feature, docs or test task in an open source project that merges outside
/// pull requests.
class IssuePick {
  final String repoFullName;
  final String repoUrl;
  final String repoDescription;
  final String? language;
  final int stars;
  final int number;
  final String title;
  final String url;
  final String bodyPreview;
  final List<String> labels;
  final String difficulty;
  final int comments;
  final String matchReason;
  final String suggestedAction;

  /// bug, feature, docs, tests, cleanup or task.
  final String kind;

  /// Why this issue in particular, such as 'Maintainers labeled it "help wanted".'
  final String why;

  const IssuePick({
    required this.repoFullName,
    required this.repoUrl,
    required this.number,
    required this.title,
    required this.url,
    this.repoDescription = '',
    this.language,
    this.stars = 0,
    this.bodyPreview = '',
    this.labels = const [],
    this.difficulty = 'easy',
    this.comments = 0,
    this.matchReason = '',
    this.suggestedAction = 'Fix this issue',
    this.kind = 'task',
    this.why = '',
  });

  String get id => url;

  String get owner {
    final slash = repoFullName.indexOf('/');
    return slash > 0 ? repoFullName.substring(0, slash) : repoFullName;
  }

  /// The line that links a PR to this issue, which is also what the
  /// "Fix an issue" quest looks for.
  String get closingLine => 'Fixes $repoFullName#$number';

  Map<String, dynamic> toJson() => {
    'repo_full_name': repoFullName,
    'repo_url': repoUrl,
    'repo_description': repoDescription,
    'repo_language': language,
    'repo_stars': stars,
    'issue_number': number,
    'title': title,
    'url': url,
    'body_preview': bodyPreview,
    'labels': labels,
    'difficulty': difficulty,
    'comment_count': comments,
    'match_reason': matchReason,
    'suggested_action': suggestedAction,
    'kind': kind,
    'why': why,
  };

  factory IssuePick.fromJson(Map<String, dynamic> json) {
    int asInt(dynamic value) => value is num ? value.toInt() : int.tryParse('$value') ?? 0;

    return IssuePick(
      repoFullName: (json['repo_full_name'] ?? '').toString(),
      repoUrl: (json['repo_url'] ?? '').toString(),
      repoDescription: (json['repo_description'] ?? '').toString(),
      language: json['repo_language']?.toString(),
      stars: asInt(json['repo_stars']),
      number: asInt(json['issue_number']),
      title: (json['title'] ?? '').toString(),
      url: (json['url'] ?? '').toString(),
      bodyPreview: (json['body_preview'] ?? '').toString(),
      labels:
          (json['labels'] as List<dynamic>? ?? const []).map((label) => label.toString()).toList(),
      difficulty: (json['difficulty'] ?? 'easy').toString(),
      comments: asInt(json['comment_count']),
      matchReason: (json['match_reason'] ?? '').toString(),
      suggestedAction: (json['suggested_action'] ?? 'Fix this issue').toString(),
      kind: (json['kind'] ?? 'task').toString(),
      why: (json['why'] ?? '').toString(),
    );
  }

  /// Flattens `GET /recommendations` into a queue of issues.
  ///
  /// Repos keep the engine's order, but the queue takes one issue from each
  /// repo before taking a second from any, so "Skip" moves to a new project.
  static List<IssuePick> fromRecommendations(List<dynamic> recommendations) {
    final perRepo = <List<IssuePick>>[];

    for (final raw in recommendations) {
      if (raw is! Map) continue;
      final repo = Map<String, dynamic>.from(raw);
      final issues = repo['issues'] as List<dynamic>? ?? const [];
      final picks = <IssuePick>[];

      for (final rawIssue in issues) {
        if (rawIssue is! Map) continue;
        final issue = Map<String, dynamic>.from(rawIssue);
        final url = (issue['url'] ?? '').toString();
        if (url.isEmpty) continue;
        picks.add(
          IssuePick.fromJson({
            ...issue,
            'repo_full_name': repo['repo_full_name'],
            'repo_url': repo['repo_url'],
            'repo_description': repo['repo_description'],
            'repo_language': repo['repo_language'],
            'repo_stars': repo['repo_stars'],
            'match_reason': repo['match_reason'],
          }),
        );
      }
      if (picks.isNotEmpty) perRepo.add(picks);
    }

    final queue = <IssuePick>[];
    final seen = <String>{};
    var round = 0;
    var added = true;
    while (added) {
      added = false;
      for (final picks in perRepo) {
        if (round < picks.length) {
          final pick = picks[round];
          if (seen.add(pick.id)) queue.add(pick);
          added = true;
        }
      }
      round++;
    }
    return queue;
  }
}

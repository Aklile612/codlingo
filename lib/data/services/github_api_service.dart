import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';

/// Activity counts read straight from the GitHub events feed. Used to show
/// quest progress when the Codlingo server can't be reached.
class LocalActivity {
  final int commits;
  final int pullRequests;
  final int reviews;
  final int issuesClosed;

  const LocalActivity({
    this.commits = 0,
    this.pullRequests = 0,
    this.reviews = 0,
    this.issuesClosed = 0,
  });
}

/// Talks to GitHub directly with the user's own token.
///
/// The OAuth code-for-token exchange is not here on purpose: it needs the
/// client secret, which only the backend holds.
class GitHubApiService {
  late final Dio _dio;

  GitHubApiService() {
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.githubApiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Accept': 'application/vnd.github+json'},
      ),
    );
  }

  void setAccessToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAccessToken() {
    _dio.options.headers.remove('Authorization');
  }

  Future<Map<String, dynamic>> fetchUserProfile() async {
    final response = await _dio.get<Map<String, dynamic>>('/user');
    return response.data ?? const {};
  }

  /// The last year of contributions via GraphQL.
  Future<Map<String, dynamic>> fetchContributions(String username) async {
    const query = r'''
    query($username: String!) {
      user(login: $username) {
        contributionsCollection {
          totalCommitContributions
          totalPullRequestContributions
          totalPullRequestReviewContributions
          totalIssueContributions
          contributionCalendar {
            totalContributions
            weeks {
              contributionDays {
                contributionCount
                date
              }
            }
          }
        }
      }
    }
    ''';

    final response = await _dio.post<Map<String, dynamic>>(
      AppConstants.githubGraphqlUrl,
      data: {
        'query': query,
        'variables': {'username': username},
      },
    );

    final data = response.data?['data'];
    final user = data is Map ? data['user'] : null;
    final collection = user is Map ? user['contributionsCollection'] : null;
    if (collection is! Map) {
      throw StateError('GitHub returned no contribution data for $username');
    }
    return Map<String, dynamic>.from(collection);
  }

  /// The issue's state, assignees and the pull requests that mention or link
  /// it, for following a fix from pull request to merge. Null if the repo or
  /// issue no longer exists.
  Future<Map<String, dynamic>?> fetchIssueTrack(String repoFullName, int number) async {
    const query = r'''
    query($owner: String!, $name: String!, $number: Int!) {
      repository(owner: $owner, name: $name) {
        issue(number: $number) {
          state
          assignees(first: 5) { nodes { login } }
          timelineItems(last: 50, itemTypes: [CROSS_REFERENCED_EVENT, CONNECTED_EVENT]) {
            nodes {
              __typename
              ... on CrossReferencedEvent { source { __typename ...pr } }
              ... on ConnectedEvent { subject { __typename ...pr } }
            }
          }
        }
      }
    }
    fragment pr on PullRequest {
      number
      url
      state
      merged
      isDraft
      reviewDecision
      author { login }
    }
    ''';

    final slash = repoFullName.indexOf('/');
    if (slash <= 0) return null;
    final response = await _dio.post<Map<String, dynamic>>(
      AppConstants.githubGraphqlUrl,
      data: {
        'query': query,
        'variables': {
          'owner': repoFullName.substring(0, slash),
          'name': repoFullName.substring(slash + 1),
          'number': number,
        },
      },
    );

    final data = response.data?['data'];
    final repository = data is Map ? data['repository'] : null;
    final issue = repository is Map ? repository['issue'] : null;
    return issue is Map ? Map<String, dynamic>.from(issue) : null;
  }

  /// Contributions per day, keyed `YYYY-MM-DD`.
  Map<String, int> extractContributionCounts(Map<String, dynamic> contributions) {
    final counts = <String, int>{};
    final calendar = contributions['contributionCalendar'];
    if (calendar is! Map) return counts;
    final weeks = calendar['weeks'];
    if (weeks is! List) return counts;

    for (final week in weeks) {
      if (week is! Map) continue;
      final days = week['contributionDays'];
      if (days is! List) continue;
      for (final day in days) {
        if (day is! Map) continue;
        final date = day['date'];
        final count = day['contributionCount'];
        if (date is String && count is num) counts[date] = count.toInt();
      }
    }
    return counts;
  }

  int totalFrom(Map<String, dynamic> contributions, String field) {
    final value =
        field == 'totalContributions'
            ? (contributions['contributionCalendar'] is Map
                ? contributions['contributionCalendar']['totalContributions']
                : null)
            : contributions[field];
    return value is num ? value.toInt() : 0;
  }

  /// Counts activity from the events feed since [since]. The feed lags and
  /// can't see PRs that link an issue, so the backend's numbers are better;
  /// this is the offline fallback.
  Future<LocalActivity> fetchActivitySince(String username, DateTime since) async {
    final response = await _dio.get<List<dynamic>>(
      '/users/$username/events',
      queryParameters: {'per_page': 100},
    );

    var commits = 0;
    var pullRequests = 0;
    var reviews = 0;
    var issuesClosed = 0;

    for (final raw in response.data ?? const []) {
      if (raw is! Map) continue;
      final createdAt = DateTime.tryParse('${raw['created_at']}');
      if (createdAt == null || createdAt.isBefore(since)) continue;
      final payload = raw['payload'] is Map ? raw['payload'] as Map : const {};

      switch (raw['type']) {
        case 'PushEvent':
          final list = payload['commits'];
          final size = payload['size'];
          final n =
              list is List && list.isNotEmpty
                  ? list.length
                  : (size is num && size > 0 ? size.toInt() : 1);
          commits += n;
        case 'PullRequestEvent':
          if (payload['action'] == 'opened') pullRequests++;
        case 'PullRequestReviewEvent':
          reviews++;
        case 'IssuesEvent':
          if (payload['action'] == 'closed') issuesClosed++;
      }
    }

    return LocalActivity(
      commits: commits,
      pullRequests: pullRequests,
      reviews: reviews,
      issuesClosed: issuesClosed,
    );
  }
}

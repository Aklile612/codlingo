import 'package:dio/dio.dart';
import '../../core/constants/app_constants.dart';

bool isSameUtcCalendarDay(DateTime first, DateTime second) {
  final firstUtc = first.toUtc();
  final secondUtc = second.toUtc();
  return firstUtc.year == secondUtc.year &&
      firstUtc.month == secondUtc.month &&
      firstUtc.day == secondUtc.day;
}

bool isWithinLastDays(DateTime time, DateTime now, int days) {
  final end = now.toUtc();
  final start = end.subtract(Duration(days: days));
  final value = time.toUtc();
  return !value.isBefore(start) && value.isBefore(end.add(const Duration(days: 1)));
}

class GitHubApiService {
  late final Dio _dio;
  String? _accessToken;

  GitHubApiService() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.githubApiBaseUrl,
      headers: {
        'Accept': 'application/vnd.github.v3+json',
      },
    ));
  }

  void setAccessToken(String token) {
    _accessToken = token;
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  /// Exchange OAuth code for access token
  Future<String> exchangeCodeForToken(String code) async {
    final response = await Dio().post(
      AppConstants.githubTokenUrl,
      data: {
        'client_id': AppConstants.githubClientId,
        'client_secret': AppConstants.githubClientSecret,
        'code': code,
        'redirect_uri': AppConstants.githubRedirectUri,
      },
      options: Options(
        headers: {'Accept': 'application/json'},
      ),
    );
    final token = response.data['access_token'] as String;
    setAccessToken(token);
    return token;
  }

  /// Fetch current user profile
  Future<Map<String, dynamic>> fetchUserProfile() async {
    final response = await _dio.get('/user');
    return response.data as Map<String, dynamic>;
  }

  /// Fetch contribution data using GraphQL
  Future<Map<String, dynamic>> fetchContributions(String username) async {
    const query = '''
    query(\$username: String!) {
      user(login: \$username) {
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
                color
              }
            }
          }
        }
      }
    }
    ''';

    final response = await Dio().post(
      AppConstants.githubGraphqlUrl,
      data: {
        'query': query,
        'variables': {'username': username},
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer $_accessToken',
          'Content-Type': 'application/json',
        },
      ),
    );

    return response.data['data']['user']['contributionsCollection']
        as Map<String, dynamic>;
  }

  /// Fetch today's events, mapping natively to the precise Server-Side GMT boundary.
  Future<List<Map<String, dynamic>>> fetchTodayEvents(String username) async {
    final events = await fetchRecentEvents(username, daysBack: 1);
    final today = DateTime.now();

    return events.where((event) {
      final eventTime = DateTime.parse(event['created_at'] as String);
      return isSameUtcCalendarDay(eventTime, today);
    }).toList();
  }

  /// Fetch recent events from GitHub within the last [daysBack] days.
  Future<List<Map<String, dynamic>>> fetchRecentEvents(String username,
      {int daysBack = 7}) async {
    final response = await _dio.get(
      '/users/$username/events',
      queryParameters: {'per_page': 100},
    );

    final now = DateTime.now();
    return (response.data as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where((event) {
          final eventTime = DateTime.parse(event['created_at'] as String);
          return isWithinLastDays(eventTime, now, daysBack);
        })
        .toList();
  }

  /// Count today's commits from payload
  int countCommitsFromEvents(List<Map<String, dynamic>> events) {
    int commitCount = 0;
    for (var e in events) {
      if (e['type'] == 'PushEvent') {
        final commits = e['payload']?['commits'] as List?;
        // If they fired a PushEvent, they inherently pushed at least one delta.
        commitCount += (commits?.length ?? 0) > 0 ? (commits?.length ?? 1) : 1;
      }
    }
    return commitCount;
  }

  /// Count today's PRs from payload
  int countPRsFromEvents(List<Map<String, dynamic>> events) {
    return events
        .where((e) =>
            e['type'] == 'PullRequestEvent' &&
            e['payload']?['action'] == 'opened')
        .length;
  }

  /// Count today's reviews from payload
  int countReviewsFromEvents(List<Map<String, dynamic>> events) {
    return events
        .where((e) => e['type'] == 'PullRequestReviewEvent')
        .length;
  }

  /// Count today's issue closures from payload
  int countIssuesClosedFromEvents(List<Map<String, dynamic>> events) {
    return events
        .where((e) =>
            e['type'] == 'IssuesEvent' &&
            e['payload']?['action'] == 'closed')
        .length;
  }

  /// Extract contribution days as DateTime list (duplicates represent count)
  List<DateTime> extractContributionDates(Map<String, dynamic> contributions) {
    final calendar = contributions['contributionCalendar'] as Map<String, dynamic>;
    final weeks = calendar['weeks'] as List<dynamic>;
    final dates = <DateTime>[];

    for (final week in weeks) {
      final days = (week as Map<String, dynamic>)['contributionDays'] as List<dynamic>;
      for (final day in days) {
        final dayMap = day as Map<String, dynamic>;
        final count = dayMap['contributionCount'] as int;
        if (count > 0) {
          final date = DateTime.parse(dayMap['date'] as String);
          for (var i = 0; i < count; i++) {
            dates.add(date);
          }
        }
      }
    }

    return dates;
  }

  /// Extract contribution counts keyed by ISO date string.
  Map<String, int> extractContributionCounts(Map<String, dynamic> contributions) {
    final calendar = contributions['contributionCalendar'] as Map<String, dynamic>;
    final weeks = calendar['weeks'] as List<dynamic>;
    final counts = <String, int>{};

    for (final week in weeks) {
      final days = (week as Map<String, dynamic>)['contributionDays'] as List<dynamic>;
      for (final day in days) {
        final dayMap = day as Map<String, dynamic>;
        final date = dayMap['date'] as String;
        counts[date] = (dayMap['contributionCount'] as int);
      }
    }

    return counts;
  }

  /// Extract full contribution calendar for heatmap
  List<Map<String, dynamic>> extractContributionCalendar(
      Map<String, dynamic> contributions) {
    final calendar = contributions['contributionCalendar'] as Map<String, dynamic>;
    final weeks = calendar['weeks'] as List<dynamic>;
    final allDays = <Map<String, dynamic>>[];

    for (final week in weeks) {
      final days = (week as Map<String, dynamic>)['contributionDays'] as List<dynamic>;
      for (final day in days) {
        allDays.add(day as Map<String, dynamic>);
      }
    }

    return allDays;
  }
}
// codelingo-149

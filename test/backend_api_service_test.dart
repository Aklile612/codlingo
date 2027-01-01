import 'dart:convert';
import 'dart:typed_data';

import 'package:codlingo/data/services/backend_api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const hosted = 'https://codlingo.ethiodeploy.app/api/v1';

/// Answers each request with the next scripted reply: a status code, or a
/// [DioExceptionType] to fail with. The last reply repeats once they run out.
class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this.replies);

  final List<Object> replies;
  final List<RequestOptions> requests = [];
  Object _last = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final reply = _last = replies.isEmpty ? _last : replies.removeAt(0);
    if (reply is DioExceptionType) {
      throw DioException(requestOptions: options, type: reply);
    }
    final status = reply as int;
    final body =
        options.path.endsWith('/exchange')
            ? {'access_token': 'gho_token', 'user': <String, dynamic>{}}
            : {'status': status == 200 ? 'ok' : 'starting'};
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}

  List<String> get paths => [for (final r in requests) r.uri.path];
}

BackendApiService service(ScriptedAdapter adapter, {Duration budget = const Duration(seconds: 2)}) {
  final dio = Dio(BaseOptions(baseUrl: hosted))..httpClientAdapter = adapter;
  return BackendApiService(dio: dio, wakeUpBudget: budget, wakeUpPause: Duration.zero);
}

DioException failure(String url, DioExceptionType type, {int? status, Object? data}) {
  final options = RequestOptions(path: url);
  return DioException(
    requestOptions: options,
    type: type,
    response:
        status == null ? null : Response(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  test('the health check sits beside the API', () {
    expect(
      BackendApiService.healthUri(hosted).toString(),
      'https://codlingo.ethiodeploy.app/health',
    );
    expect(
      BackendApiService.healthUri('http://10.251.67.76:8000/api/v1').toString(),
      'http://10.251.67.76:8000/health',
    );
  });

  group('wakeUp', () {
    test('keeps asking until the server answers', () async {
      final adapter = ScriptedAdapter([503, DioExceptionType.connectionError, 200]);
      expect(await service(adapter).wakeUp(), isTrue);
      expect(adapter.paths, ['/health', '/health', '/health']);
    });

    test('calls made while one is running share it', () async {
      final adapter = ScriptedAdapter([503, 200]);
      final api = service(adapter);
      final results = await Future.wait([api.wakeUp(), api.wakeUp(), api.wakeUp()]);
      expect(results, [true, true, true]);
      expect(adapter.requests, hasLength(2));
    });

    test('stops early when the phone can\'t connect at all', () async {
      final adapter = ScriptedAdapter([DioExceptionType.connectionError]);
      final api = service(adapter, budget: const Duration(minutes: 5));
      expect(await api.wakeUp(), isFalse);
      expect(adapter.requests, hasLength(BackendApiService.maxConnectFailures));
    });

    test('gives up when the budget runs out', () async {
      final adapter = ScriptedAdapter([503]);
      final api = service(adapter, budget: const Duration(milliseconds: 50));
      expect(await api.wakeUp(), isFalse);
    });
  });

  group('exchangeGitHubCode', () {
    test('wakes the server before sending the single-use code', () async {
      final adapter = ScriptedAdapter([503, 200, 200]);
      final response = await service(adapter).exchangeGitHubCode('code');
      expect(response['access_token'], 'gho_token');
      expect(adapter.paths, ['/health', '/health', '/api/v1/auth/github/exchange']);
    });

    test('sends the code again if it never reached the server', () async {
      final adapter = ScriptedAdapter([200, DioExceptionType.connectionError, 200, 200]);
      final response = await service(adapter).exchangeGitHubCode('code');
      expect(response['access_token'], 'gho_token');
      expect(adapter.paths, [
        '/health',
        '/api/v1/auth/github/exchange',
        '/health',
        '/api/v1/auth/github/exchange',
      ]);
    });

    test("doesn't resend a code the server may already have used", () async {
      final adapter = ScriptedAdapter([200, DioExceptionType.receiveTimeout]);
      await expectLater(
        service(adapter).exchangeGitHubCode('code'),
        throwsA(isA<DioException>().having((e) => e.type, 'type', DioExceptionType.receiveTimeout)),
      );
      expect(adapter.paths.where((p) => p.endsWith('/exchange')), hasLength(1));
    });
  });

  group('describeError', () {
    String describe(DioException error, {String apiBaseUrl = hosted}) =>
        BackendApiService.describeError(error, apiBaseUrl: apiBaseUrl);

    test('a hosted server gets internet advice, not same-network advice', () {
      final message = describe(failure('$hosted/quests', DioExceptionType.connectionError));
      expect(
        message,
        "Can't reach the Codlingo server. Check your internet connection and try again.",
      );
    });

    test('a laptop backend still gets the same-network hint', () {
      const lan = 'http://192.168.1.20:8000/api/v1';
      final message = describe(
        failure('$lan/quests', DioExceptionType.connectionTimeout),
        apiBaseUrl: lan,
      );
      expect(message, contains('same network'));
      expect(message, contains(lan));
    });

    test('GitHub failures name GitHub', () {
      expect(
        describe(failure('https://api.github.com/user', DioExceptionType.connectionError)),
        "Can't reach GitHub. Check your internet connection and try again.",
      );
      expect(
        describe(failure('https://api.github.com/graphql', DioExceptionType.receiveTimeout)),
        'GitHub took too long to answer. Try again in a moment.',
      );
    });

    test('a slow server says it may have been starting up', () {
      final message = describe(
        failure('$hosted/auth/github/exchange', DioExceptionType.receiveTimeout),
      );
      expect(message, contains('starting up'));
    });

    test("the server's own explanation is passed through", () {
      final message = describe(
        failure(
          '$hosted/auth/github/exchange',
          DioExceptionType.badResponse,
          status: 400,
          data: {'detail': 'GitHub rejected the sign-in code.'},
        ),
      );
      expect(message, 'GitHub rejected the sign-in code.');
    });
  });

  test('local network addresses', () {
    for (final host in [
      'localhost',
      '10.0.2.2',
      '127.0.0.1',
      '192.168.1.5',
      '172.20.0.3',
      'mac.local',
    ]) {
      expect(BackendApiService.isLocalNetworkAddress(host), isTrue, reason: host);
    }
    for (final host in ['codlingo.ethiodeploy.app', '104.21.58.26', '172.67.155.8', '8.8.8.8']) {
      expect(BackendApiService.isLocalNetworkAddress(host), isFalse, reason: host);
    }
  });
}

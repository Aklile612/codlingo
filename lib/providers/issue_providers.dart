import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants/app_constants.dart';
import '../data/services/backend_api_service.dart';
import '../domain/entities/issue_pick.dart';
import '../domain/entities/issue_track.dart';
import 'auth_providers.dart';

class IssuePicksState {
  final List<IssuePick> picks;
  final Set<String> skipped;
  final IssuePick? started;
  final DateTime? startedAt;
  final bool isLoading;
  final bool loaded;
  final String? error;

  const IssuePicksState({
    this.picks = const [],
    this.skipped = const {},
    this.started,
    this.startedAt,
    this.isLoading = false,
    this.loaded = false,
    this.error,
  });

  /// Issues still on offer: not skipped, and not the one being worked on.
  List<IssuePick> get queue =>
      picks.where((pick) => !skipped.contains(pick.id) && pick.id != started?.id).toList();

  IssuePick? get next {
    final remaining = queue;
    return remaining.isEmpty ? null : remaining.first;
  }

  IssuePicksState copyWith({
    List<IssuePick>? picks,
    Set<String>? skipped,
    IssuePick? started,
    DateTime? startedAt,
    bool clearStarted = false,
    bool? isLoading,
    bool? loaded,
    String? error,
    bool clearError = false,
  }) {
    return IssuePicksState(
      picks: picks ?? this.picks,
      skipped: skipped ?? this.skipped,
      started: clearStarted ? null : (started ?? this.started),
      startedAt: clearStarted ? null : (startedAt ?? this.startedAt),
      isLoading: isLoading ?? this.isLoading,
      loaded: loaded ?? this.loaded,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class IssuePicksNotifier extends StateNotifier<IssuePicksState> {
  IssuePicksNotifier(this._ref) : super(const IssuePicksState()) {
    _ref.listen<AuthState>(authProvider, (previous, next) {
      final wasIn = previous?.status == AuthStatus.authenticated;
      final isIn = next.status == AuthStatus.authenticated;
      if (isIn && !wasIn) load();
      if (!isIn && wasIn) state = const IssuePicksState();
    });
    if (_ref.read(authProvider).status == AuthStatus.authenticated) {
      Future.microtask(load);
    }
  }

  final Ref _ref;

  Future<void> load({bool forceRefresh = false}) async {
    final auth = _ref.read(authProvider);
    if (auth.user == null || state.isLoading) return;

    state = state.copyWith(isLoading: true, clearError: true);
    await _restoreLocal();

    if (auth.isDemo) {
      state = state.copyWith(
        isLoading: false,
        loaded: true,
        error: 'Sign in with GitHub to get open issues matched to the languages you use.',
      );
      return;
    }

    try {
      final response = await _ref
          .read(backendApiServiceProvider)
          .fetchRecommendations(forceRefresh: forceRefresh);
      // Signed out or switched accounts while this was loading.
      if (!mounted || _ref.read(authProvider).accessToken != auth.accessToken) return;
      final picks = IssuePick.fromRecommendations(
        response['recommendations'] as List<dynamic>? ?? const [],
      );
      state = state.copyWith(picks: picks, isLoading: false, loaded: true, clearError: true);
    } catch (error) {
      debugPrint('Recommendations unavailable: $error');
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        loaded: true,
        error: BackendApiService.describeError(error),
      );
    }
  }

  Future<void> _restoreLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final skipped = prefs.getStringList(AppConstants.keySkippedIssues) ?? const [];
    IssuePick? started;
    DateTime? startedAt;
    final raw = prefs.getString(AppConstants.keyStartedIssue);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          started = IssuePick.fromJson(Map<String, dynamic>.from(map['pick'] as Map));
          startedAt = DateTime.tryParse('${map['started_at']}');
        }
      } catch (_) {
        await prefs.remove(AppConstants.keyStartedIssue);
      }
    }
    state = state.copyWith(
      skipped: skipped.toSet(),
      started: started,
      startedAt: startedAt,
      clearStarted: started == null,
    );
  }

  /// Hides an issue for good on this device.
  Future<void> skip(IssuePick pick) async {
    final skipped = {...state.skipped, pick.id};
    state = state.copyWith(skipped: skipped);
    final prefs = await SharedPreferences.getInstance();
    final list = skipped.toList();
    // Keep the most recent 300 so the list can't grow forever.
    await prefs.setStringList(
      AppConstants.keySkippedIssues,
      list.length > 300 ? list.sublist(list.length - 300) : list,
    );
    if (state.queue.isEmpty && !state.isLoading) {
      await load(forceRefresh: true);
    }
  }

  /// Marks an issue as the one the user is working on.
  Future<void> start(IssuePick pick) async {
    final now = DateTime.now();
    state = state.copyWith(started: pick, startedAt: now);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AppConstants.keyStartedIssue,
      jsonEncode({'pick': pick.toJson(), 'started_at': now.toIso8601String()}),
    );
  }

  /// Stops working on the current issue. It won't be offered again.
  Future<void> drop() async {
    final started = state.started;
    state = state.copyWith(clearStarted: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyStartedIssue);
    if (started != null) await skip(started);
  }

  /// Marks the current issue as done and clears it.
  Future<void> finish() async => drop();
}

final issuePicksProvider = StateNotifierProvider<IssuePicksNotifier, IssuePicksState>((ref) {
  return IssuePicksNotifier(ref);
});

/// Where the fix for the started issue stands on GitHub: no pull request yet,
/// in review, changes requested, merged, or closed by someone else.
///
/// Null when no issue is started. The app re-reads it when it comes back to
/// the foreground and on pull-to-refresh.
final issueTrackProvider = FutureProvider<IssueTrack?>((ref) async {
  // Keyed on the URL: the started pick is re-read from storage on every load,
  // which would otherwise refetch for the same issue.
  final startedUrl = ref.watch(issuePicksProvider.select((s) => s.started?.url));
  final username = ref.watch(currentUserProvider.select((u) => u?.githubUsername ?? ''));
  final isDemo = ref.watch(authProvider.select((a) => a.isDemo));
  final started = ref.read(issuePicksProvider).started;
  if (startedUrl == null || started == null || username.isEmpty || isDemo) return null;

  final issue = await ref
      .read(githubApiServiceProvider)
      .fetchIssueTrack(started.repoFullName, started.number);
  if (issue == null) return null;
  return IssueTrack.fromGraphQL(issueUrl: started.url, issue: issue, username: username);
});

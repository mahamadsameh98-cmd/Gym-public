import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/workout_session.dart';

/// Where a member's sessions live.
///
/// This interface is the seam: no screen reads or writes a session through
/// anything else, so the Firestore version drops in behind these methods
/// without a screen changing. When it moves, a member's sessions are readable
/// by that member alone; a coach sees nothing until there is a deliberate
/// share, and nothing here assumes otherwise.
abstract class WorkoutSessionStore {
  /// Starts a session. A member has at most one running at a time, so this
  /// returns the one already running rather than opening a second.
  Future<WorkoutSession> start(WorkoutSession session);

  Future<void> save(WorkoutSession session);

  /// Every session for this member, newest first, whatever its status.
  Future<List<WorkoutSession>> all(String memberId);

  /// The session still running, if there is one. This is what makes a session
  /// resumable after the app is closed.
  Future<WorkoutSession?> running(String memberId);

  /// Finishes it. The only path to a completed record.
  Future<WorkoutSession?> finish(String memberId, String sessionId, DateTime at);

  /// Closes it without finishing. Kept and shown as abandoned.
  Future<WorkoutSession?> abandon(String memberId, String sessionId, DateTime at);
}

/// The local store, keyed per member.
class PrefsWorkoutSessionStore implements WorkoutSessionStore {
  PrefsWorkoutSessionStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String keyFor(String memberId) => 'workout_sessions_v1:$memberId';

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  @override
  Future<List<WorkoutSession>> all(String memberId) async {
    final SharedPreferences store = await _store;
    final String? raw = store.getString(keyFor(memberId));
    if (raw == null || raw.isEmpty) {
      return <WorkoutSession>[];
    }
    final List<dynamic> rows = jsonDecode(raw) as List<dynamic>;
    final List<WorkoutSession> sessions = <WorkoutSession>[
      for (final dynamic row in rows)
        WorkoutSession.fromJson(row as Map<String, dynamic>),
    ];
    sessions.sort((WorkoutSession a, WorkoutSession b) =>
        b.startedAt.compareTo(a.startedAt));
    return sessions;
  }

  Future<void> _write(String memberId, List<WorkoutSession> sessions) async {
    final SharedPreferences store = await _store;
    await store.setString(
      keyFor(memberId),
      jsonEncode(sessions.map((WorkoutSession s) => s.toJson()).toList()),
    );
  }

  @override
  Future<WorkoutSession> start(WorkoutSession session) async {
    final List<WorkoutSession> sessions = await all(session.memberId);
    final WorkoutSession? live = sessions
        .where((WorkoutSession s) => s.status == SessionStatus.running)
        .firstOrNull;
    if (live != null) {
      return live;
    }
    sessions.add(session);
    await _write(session.memberId, sessions);
    return session;
  }

  @override
  Future<void> save(WorkoutSession session) async {
    final List<WorkoutSession> sessions = await all(session.memberId);
    final int at =
        sessions.indexWhere((WorkoutSession s) => s.id == session.id);
    if (at >= 0) {
      sessions[at] = session;
    } else {
      sessions.add(session);
    }
    await _write(session.memberId, sessions);
  }

  @override
  Future<WorkoutSession?> running(String memberId) async {
    final List<WorkoutSession> sessions = await all(memberId);
    return sessions
        .where((WorkoutSession s) => s.status == SessionStatus.running)
        .firstOrNull;
  }

  @override
  Future<WorkoutSession?> finish(
      String memberId, String sessionId, DateTime at) async {
    final List<WorkoutSession> sessions = await all(memberId);
    final int i = sessions.indexWhere((WorkoutSession s) => s.id == sessionId);
    if (i < 0) {
      return null;
    }
    // Only a running session can be finished: finishing twice would make two
    // completions out of one session.
    if (sessions[i].status != SessionStatus.running) {
      return sessions[i];
    }
    sessions[i] = sessions[i].withStatus(SessionStatus.completed, at);
    await _write(memberId, sessions);
    return sessions[i];
  }

  @override
  Future<WorkoutSession?> abandon(
      String memberId, String sessionId, DateTime at) async {
    final List<WorkoutSession> sessions = await all(memberId);
    final int i = sessions.indexWhere((WorkoutSession s) => s.id == sessionId);
    if (i < 0) {
      return null;
    }
    if (sessions[i].status != SessionStatus.running) {
      return sessions[i];
    }
    sessions[i] = sessions[i].withStatus(SessionStatus.abandoned, at);
    await _write(memberId, sessions);
    return sessions[i];
  }
}

/// The same store, in memory, for tests and previews.
class MemoryWorkoutSessionStore implements WorkoutSessionStore {
  final Map<String, List<WorkoutSession>> _byMember =
      <String, List<WorkoutSession>>{};

  List<WorkoutSession> _list(String memberId) =>
      _byMember.putIfAbsent(memberId, () => <WorkoutSession>[]);

  @override
  Future<List<WorkoutSession>> all(String memberId) async {
    final List<WorkoutSession> sessions = <WorkoutSession>[..._list(memberId)];
    sessions.sort((WorkoutSession a, WorkoutSession b) =>
        b.startedAt.compareTo(a.startedAt));
    return sessions;
  }

  @override
  Future<WorkoutSession> start(WorkoutSession session) async {
    final WorkoutSession? live = await running(session.memberId);
    if (live != null) {
      return live;
    }
    _list(session.memberId).add(session);
    return session;
  }

  @override
  Future<void> save(WorkoutSession session) async {
    final List<WorkoutSession> sessions = _list(session.memberId);
    final int at = sessions.indexWhere((WorkoutSession s) => s.id == session.id);
    if (at >= 0) {
      sessions[at] = session;
    } else {
      sessions.add(session);
    }
  }

  @override
  Future<WorkoutSession?> running(String memberId) async {
    for (final WorkoutSession s in _list(memberId)) {
      if (s.status == SessionStatus.running) {
        return s;
      }
    }
    return null;
  }

  @override
  Future<WorkoutSession?> finish(
      String memberId, String sessionId, DateTime at) async {
    for (int i = 0; i < _list(memberId).length; i++) {
      final WorkoutSession s = _list(memberId)[i];
      if (s.id != sessionId) continue;
      if (s.status != SessionStatus.running) return s;
      final WorkoutSession next = s.withStatus(SessionStatus.completed, at);
      _list(memberId)[i] = next;
      return next;
    }
    return null;
  }

  @override
  Future<WorkoutSession?> abandon(
      String memberId, String sessionId, DateTime at) async {
    for (int i = 0; i < _list(memberId).length; i++) {
      final WorkoutSession s = _list(memberId)[i];
      if (s.id != sessionId) continue;
      if (s.status != SessionStatus.running) return s;
      final WorkoutSession next = s.withStatus(SessionStatus.abandoned, at);
      _list(memberId)[i] = next;
      return next;
    }
    return null;
  }
}

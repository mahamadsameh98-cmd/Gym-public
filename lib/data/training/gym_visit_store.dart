import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/visit.dart';

/// Where a member's gym visits live.
///
/// A visit is written by a check-in and by nothing else. It is never derived
/// from a workout session: a member who walks in and trains nothing still has
/// his visit, and a member who trains without checking in still has no visit.
///
/// The interface is the seam. Screens do not touch storage, so the Firestore
/// version drops in behind these methods, and a member's visits stay readable
/// by that member alone.
abstract class GymVisitStore {
  Future<void> record(Visit visit);

  /// Every visit for this member, newest first.
  Future<List<Visit>> all(String memberId);

  Future<Visit?> last(String memberId);
}

class PrefsGymVisitStore implements GymVisitStore {
  PrefsGymVisitStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String keyFor(String memberId) => 'gym_visits_v1:$memberId';

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  @override
  Future<List<Visit>> all(String memberId) async {
    final SharedPreferences store = await _store;
    final String? raw = store.getString(keyFor(memberId));
    if (raw == null || raw.isEmpty) {
      return <Visit>[];
    }
    final List<dynamic> rows = jsonDecode(raw) as List<dynamic>;
    final List<Visit> visits = <Visit>[
      for (final dynamic row in rows) _fromJson(row as Map<String, dynamic>),
    ];
    visits.sort((Visit a, Visit b) => b.startedAt.compareTo(a.startedAt));
    return visits;
  }

  @override
  Future<void> record(Visit visit) async {
    final List<Visit> visits = await all(visit.memberId);
    if (visits.any((Visit v) => v.id == visit.id)) {
      return;
    }
    visits.add(visit);
    final SharedPreferences store = await _store;
    await store.setString(
      keyFor(visit.memberId),
      jsonEncode(<Map<String, Object?>>[
        for (final Visit v in visits)
          <String, Object?>{
            'id': v.id,
            'memberId': v.memberId,
            'gymId': v.gymId,
            'gymName': v.gymName,
            'startedAt': v.startedAt.toIso8601String(),
            'minutes': v.minutes,
            'rating': v.rating,
            'note': v.note,
          },
      ]),
    );
  }

  @override
  Future<Visit?> last(String memberId) async {
    final List<Visit> visits = await all(memberId);
    return visits.isEmpty ? null : visits.first;
  }

  static Visit _fromJson(Map<String, dynamic> row) => Visit(
        id: row['id'] as String,
        memberId: row['memberId'] as String? ?? '',
        gymId: row['gymId'] as String,
        gymName: row['gymName'] as String,
        startedAt: DateTime.parse(row['startedAt'] as String),
        minutes: (row['minutes'] as num?)?.toInt() ?? 0,
        rating: (row['rating'] as num?)?.toInt(),
        note: row['note'] as String? ?? '',
      );
}

class MemoryGymVisitStore implements GymVisitStore {
  final Map<String, List<Visit>> _byMember = <String, List<Visit>>{};

  @override
  Future<List<Visit>> all(String memberId) async {
    final List<Visit> visits =
        <Visit>[..._byMember.putIfAbsent(memberId, () => <Visit>[])];
    visits.sort((Visit a, Visit b) => b.startedAt.compareTo(a.startedAt));
    return visits;
  }

  @override
  Future<void> record(Visit visit) async {
    final List<Visit> visits =
        _byMember.putIfAbsent(visit.memberId, () => <Visit>[]);
    if (visits.any((Visit v) => v.id == visit.id)) {
      return;
    }
    visits.add(visit);
  }

  @override
  Future<Visit?> last(String memberId) async {
    final List<Visit> visits = await all(memberId);
    return visits.isEmpty ? null : visits.first;
  }
}

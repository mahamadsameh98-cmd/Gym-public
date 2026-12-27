import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/coach_session.dart';

/// What a coach sells, and what he charges for it.
///
/// This is the set-and-forget half of his dashboard: he writes it once and then
/// lives with it, so every field here is something he sets rather than
/// re-enters. The public profile reads these offers; the booking flow reads the
/// same list, so a price cannot exist in two places.
abstract class CoachServicesStore {
  Future<List<CoachSessionOffer>> offers(String coachId);

  Future<void> save(String coachId, List<CoachSessionOffer> offers);
}

class PrefsCoachServicesStore implements CoachServicesStore {
  PrefsCoachServicesStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String keyFor(String coachId) => 'coach_services_v1:$coachId';

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  @override
  Future<List<CoachSessionOffer>> offers(String coachId) async {
    final SharedPreferences store = await _store;
    final String? raw = store.getString(keyFor(coachId));
    if (raw == null || raw.isEmpty) {
      return <CoachSessionOffer>[];
    }
    return <CoachSessionOffer>[
      for (final dynamic row in jsonDecode(raw) as List<dynamic>)
        _fromJson(row as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> save(String coachId, List<CoachSessionOffer> offers) async {
    final SharedPreferences store = await _store;
    await store.setString(
      keyFor(coachId),
      jsonEncode(<Map<String, Object?>>[
        for (final CoachSessionOffer o in offers)
          <String, Object?>{
            'id': o.id,
            'kind': o.kind.name,
            'title': o.title,
            'sessions': o.sessions,
            'price': o.price,
            'durationDays': o.durationDays,
          },
      ]),
    );
  }

  static CoachSessionOffer _fromJson(Map<String, dynamic> row) =>
      CoachSessionOffer(
        id: row['id'] as String,
        kind: SessionKind.values.firstWhere(
          (SessionKind k) => k.name == row['kind'],
          orElse: () => SessionKind.single,
        ),
        title: row['title'] as String,
        sessions: (row['sessions'] as num).toInt(),
        price: (row['price'] as num).toInt(),
        durationDays: (row['durationDays'] as num?)?.toInt(),
      );
}

class MemoryCoachServicesStore implements CoachServicesStore {
  final Map<String, List<CoachSessionOffer>> _byCoach =
      <String, List<CoachSessionOffer>>{};

  @override
  Future<List<CoachSessionOffer>> offers(String coachId) async =>
      <CoachSessionOffer>[..._byCoach.putIfAbsent(coachId, () => <CoachSessionOffer>[])];

  @override
  Future<void> save(String coachId, List<CoachSessionOffer> offers) async {
    _byCoach[coachId] = <CoachSessionOffer>[...offers];
  }
}

/// The rules a service has to pass before it can be published.
///
/// A service with no name, no price, or a package with no duration is not a
/// service: it is a row that will confuse a member and make the coach look
/// careless. The dashboard refuses it with a reason rather than saving it.
abstract final class CoachServiceRules {
  static String? problem(CoachSessionOffer offer) {
    if (offer.title.trim().isEmpty) {
      return 'اكتب اسم الخدمة.';
    }
    if (offer.price <= 0) {
      return 'اكتب سعر أكبر من صفر.';
    }
    if (offer.sessions <= 0) {
      return 'عدد الحصص لازم يكون حصة واحدة على الأقل.';
    }
    if (offer.kind == SessionKind.pack &&
        (offer.durationDays == null || offer.durationDays! <= 1)) {
      // A package with no period is a package that never ends, and the member
      // reads the period to know whether it is still running.
      return 'الباقة لازم يكون ليها مدة بالأيام.';
    }
    return null;
  }

  static bool publishable(CoachSessionOffer offer) => problem(offer) == null;
}

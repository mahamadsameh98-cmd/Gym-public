import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/coach.dart';

/// A coach's photo and the ratings members gave him, kept per coach.
///
/// Both are facts about a coach that the app must not invent: a photo is
/// something he supplied, and a rating is something a member gave. A coach with
/// neither shows his initials and says he has no rating yet.
abstract class CoachMediaStore {
  Future<Uint8List?> photo(String coachId);

  Future<void> writePhoto(String coachId, Uint8List bytes);

  /// The wide picture across the top of the profile, supplied by the provider.
  Future<Uint8List?> cover(String providerId);

  Future<void> writeCover(String providerId, Uint8List bytes);

  /// Every star count members have left for this coach.
  Future<List<int>> ratings(String coachId);

  /// One member's rating of one provider. Keyed by the member's id, so rating
  /// again replaces his own rather than adding a second count: a member who
  /// taps four stars three times is one opinion, not three.
  Future<void> setRating(String coachId, String memberId, int stars);

  /// The reviews behind those stars: who left them and what they said.
  Future<List<CoachReview>> reviews(String providerId);

  /// Writes a review. A member's second review of the same provider replaces
  /// his first, because one member reviews a provider once.
  Future<void> setReview(CoachReview review);
}

class MemoryCoachMediaStore implements CoachMediaStore {
  final Map<String, Uint8List> photos = <String, Uint8List>{};
  final Map<String, Uint8List> covers = <String, Uint8List>{};
  final Map<String, Map<String, int>> stars = <String, Map<String, int>>{};
  final Map<String, List<CoachReview>> reviewRows =
      <String, List<CoachReview>>{};

  @override
  Future<Uint8List?> photo(String coachId) async => photos[coachId];

  @override
  Future<void> writePhoto(String coachId, Uint8List bytes) async =>
      photos[coachId] = bytes;

  @override
  Future<List<int>> ratings(String coachId) async =>
      List<int>.of((stars[coachId] ?? const <String, int>{}).values);

  @override
  Future<void> setRating(String coachId, String memberId, int value) async =>
      (stars[coachId] ??= <String, int>{})[memberId] = value;

  @override
  Future<Uint8List?> cover(String providerId) async => covers[providerId];

  @override
  Future<void> writeCover(String providerId, Uint8List bytes) async =>
      covers[providerId] = bytes;

  @override
  Future<List<CoachReview>> reviews(String providerId) async =>
      List<CoachReview>.of(reviewRows[providerId] ?? const <CoachReview>[]);

  @override
  Future<void> setReview(CoachReview review) async {
    final List<CoachReview> rows =
        reviewRows[review.providerId] ??= <CoachReview>[];
    rows.removeWhere((CoachReview r) => r.memberId == review.memberId);
    rows.add(review);
  }
}

class PrefsCoachMediaStore implements CoachMediaStore {
  static const String _photos = 'gymreach.coach.photos.v1';
  static const String _ratings = 'gymreach.coach.ratings.v1';
  static const String _covers = 'gymreach.coach.covers.v1';
  static const String _reviews = 'gymreach.coach.reviews.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Map<String, dynamic>> _map(String key) async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  @override
  Future<Uint8List?> photo(String coachId) async {
    final Map<String, dynamic> all = await _map(_photos);
    final Object? raw = all[coachId];
    if (raw is! String || raw.isEmpty) {
      return null;
    }
    try {
      return base64Decode(raw);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> writePhoto(String coachId, Uint8List bytes) async {
    final Map<String, dynamic> all = await _map(_photos);
    all[coachId] = base64Encode(bytes);
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_photos, jsonEncode(all));
  }

  @override
  Future<Uint8List?> cover(String providerId) async {
    final Map<String, dynamic> all = await _map(_covers);
    final Object? raw = all[providerId];
    if (raw is! String || raw.isEmpty) {
      return null;
    }
    try {
      return base64Decode(raw);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> writeCover(String providerId, Uint8List bytes) async {
    final Map<String, dynamic> all = await _map(_covers);
    all[providerId] = base64Encode(bytes);
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_covers, jsonEncode(all));
  }

  @override
  Future<List<CoachReview>> reviews(String providerId) async {
    final Map<String, dynamic> all = await _map(_reviews);
    final Object? raw = all[providerId];
    if (raw is! List) {
      return <CoachReview>[];
    }
    final List<CoachReview> out = <CoachReview>[];
    for (final Object? row in raw) {
      final CoachReview? review = CoachReview.fromJson(providerId, row);
      if (review != null) {
        out.add(review);
      }
    }
    return out;
  }

  @override
  Future<void> setReview(CoachReview review) async {
    final Map<String, dynamic> all = await _map(_reviews);
    final Object? raw = all[review.providerId];
    final List<dynamic> rows =
        raw is List ? List<dynamic>.of(raw) : <dynamic>[];
    // His own review is replaced, never duplicated: one member reviews a
    // provider once, and the id is what identifies his.
    rows.removeWhere((dynamic row) {
      final CoachReview? existing =
          CoachReview.fromJson(review.providerId, row);
      return existing != null && existing.memberId == review.memberId;
    });
    rows.add(review.toJson());
    all[review.providerId] = rows;
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_reviews, jsonEncode(all));
  }

  @override
  Future<List<int>> ratings(String coachId) async {
    final Map<String, dynamic> all = await _map(_ratings);
    final Object? raw = all[coachId];
    if (raw is Map) {
      return raw.values.whereType<int>().toList();
    }
    // Data written before a rating carried its member: kept, so an existing
    // device does not lose the stars it already had.
    if (raw is List) {
      return raw.whereType<int>().toList();
    }
    return <int>[];
  }

  @override
  Future<void> setRating(String coachId, String memberId, int stars) async {
    final Map<String, dynamic> all = await _map(_ratings);
    final Object? raw = all[coachId];
    final Map<String, dynamic> byMember = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    byMember[memberId] = stars;
    all[coachId] = byMember;
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_ratings, jsonEncode(all));
  }
}

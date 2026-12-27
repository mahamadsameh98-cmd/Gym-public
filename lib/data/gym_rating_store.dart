import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_rating.dart';

/// The ratings members left for gyms, kept on the device.
///
/// Same seam as the other stores: today it is local, and a server would hold
/// the same rows keyed by gym. Reads are ordered so a rating saved in one place
/// is visible to the next read, and a removed rating is gone for good.
abstract class GymRatingStore {
  Future<List<GymRating>> read();

  Future<void> write(List<GymRating> rows);

  Future<void> add(GymRating rating);

  Future<void> remove(String ratingId);
}

class MemoryGymRatingStore implements GymRatingStore {
  final List<GymRating> rows = <GymRating>[];

  @override
  Future<List<GymRating>> read() async => List<GymRating>.of(rows);

  @override
  Future<void> write(List<GymRating> next) async {
    rows
      ..clear()
      ..addAll(next);
  }

  @override
  Future<void> add(GymRating rating) async => rows.add(rating);

  @override
  Future<void> remove(String ratingId) async =>
      rows.removeWhere((GymRating r) => r.id == ratingId);
}

class PrefsGymRatingStore implements GymRatingStore {
  static const String _key = 'gymreach.gym.ratings.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  @override
  Future<List<GymRating>> read() => _serial<List<GymRating>>(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_key);
        if (raw == null || raw.isEmpty) {
          return <GymRating>[];
        }
        try {
          final Object? decoded = jsonDecode(raw);
          if (decoded is List) {
            return <GymRating>[
              for (final dynamic row in decoded)
                if (row is Map<String, dynamic>)
                  if (GymRating.fromJson(row) != null)
                    GymRating.fromJson(row)!,
            ];
          }
        } on FormatException {
          return <GymRating>[];
        }
        return <GymRating>[];
      });

  @override
  Future<void> write(List<GymRating> rows) => _serial<void>(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _key,
          jsonEncode(<Map<String, dynamic>>[
            for (final GymRating r in rows) r.toJson()
          ]),
        );
      });

  @override
  Future<void> add(GymRating rating) async {
    final List<GymRating> rows = await read();
    rows.add(rating);
    await write(rows);
  }

  @override
  Future<void> remove(String ratingId) async {
    final List<GymRating> rows = await read();
    rows.removeWhere((GymRating r) => r.id == ratingId);
    await write(rows);
  }
}

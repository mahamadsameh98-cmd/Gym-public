import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_offer.dart';

/// A gym's own offers, kept on the device.
///
/// This build has no server, so the same records would be server-side in
/// production; this file is the seam where that swap happens. Writes are
/// ordered, so two offers saved in the same moment cannot lose one another.
class GymOfferStore {
  static const String _key = 'gymreach.gym.offers.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, List<GymOffer>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, List<GymOffer>>{};
    }
    final Map<String, List<GymOffer>> out = <String, List<GymOffer>>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((String gymId, dynamic rows) {
          if (rows is List) {
            out[gymId] = <GymOffer>[
              for (final dynamic row in rows)
                if (row is Map<String, dynamic>)
                  if (GymOffer.fromJson(row) != null) GymOffer.fromJson(row)!,
            ];
          }
        });
      }
    } on FormatException {
      return <String, List<GymOffer>>{};
    }
    return out;
  }

  Future<void> _writeAll(Map<String, List<GymOffer>> all) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(<String, dynamic>{
        for (final MapEntry<String, List<GymOffer>> e in all.entries)
          e.key: <Map<String, dynamic>>[
            for (final GymOffer o in e.value) o.toJson()
          ],
      }),
    );
  }

  Future<List<GymOffer>> read(String gymId) async {
    final Map<String, List<GymOffer>> all = await _readAll();
    return List<GymOffer>.unmodifiable(all[gymId] ?? const <GymOffer>[]);
  }

  Future<void> add(GymOffer offer) => _serial(() async {
        final Map<String, List<GymOffer>> all = await _readAll();
        all[offer.gymId] = <GymOffer>[offer, ...?all[offer.gymId]];
        await _writeAll(all);
      });

  Future<void> remove(String gymId, String offerId) => _serial(() async {
        final Map<String, List<GymOffer>> all = await _readAll();
        final List<GymOffer> rows = all[gymId] ?? <GymOffer>[];
        all[gymId] = <GymOffer>[
          for (final GymOffer o in rows)
            if (o.id != offerId) o,
        ];
        await _writeAll(all);
      });
}

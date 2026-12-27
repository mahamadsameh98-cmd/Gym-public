import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_ad.dart';

/// The ads a gym runs on its own page, kept on the device.
///
/// The same seam as the offers and prices stores: these records are the gym's
/// own and would be server-side in production.
class GymAdStore {
  static const String _key = 'gymreach.gym.ads.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, List<GymAd>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, List<GymAd>>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final Map<String, List<GymAd>> out = <String, List<GymAd>>{};
        decoded.forEach((String gymId, dynamic rows) {
          if (rows is! List) {
            return;
          }
          out[gymId] = <GymAd>[
            for (final dynamic row in rows)
              if (row is Map<String, dynamic>)
                if (GymAd.fromJson(row) != null) GymAd.fromJson(row)!,
          ];
        });
        return out;
      }
    } on FormatException {
      return <String, List<GymAd>>{};
    }
    return <String, List<GymAd>>{};
  }

  Future<List<GymAd>> read(String gymId) async =>
      List<GymAd>.unmodifiable((await _readAll())[gymId] ?? const <GymAd>[]);

  Future<List<GymAd>> save(GymAd ad) => _serial(() async {
        final Map<String, List<GymAd>> all = await _readAll();
        final List<GymAd> list = <GymAd>[
          ...(all[ad.gymId] ?? const <GymAd>[]),
        ];
        final int at = list.indexWhere((GymAd a) => a.id == ad.id);
        if (at == -1) {
          list.add(ad);
        } else {
          list[at] = ad;
        }
        all[ad.gymId] = list;
        await _write(all);
        return List<GymAd>.unmodifiable(list);
      });

  Future<List<GymAd>> remove(String gymId, String id) => _serial(() async {
        final Map<String, List<GymAd>> all = await _readAll();
        final List<GymAd> list = <GymAd>[
          ...(all[gymId] ?? const <GymAd>[]),
        ]..removeWhere((GymAd a) => a.id == id);
        all[gymId] = list;
        await _write(all);
        return List<GymAd>.unmodifiable(list);
      });

  Future<void> _write(Map<String, List<GymAd>> all) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(<String, dynamic>{
        for (final MapEntry<String, List<GymAd>> e in all.entries)
          e.key: <Map<String, dynamic>>[
            for (final GymAd a in e.value) a.toJson(),
          ],
      }),
    );
  }
}

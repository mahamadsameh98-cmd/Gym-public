import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/plan.dart';

/// The day and month prices a gym set for itself, kept on the device.
///
/// The same seam as the offers store: these records would be server-side in
/// production, and the app reads them through the client either way.
class GymPricesStore {
  static const String _key = 'gymreach.gym.prices.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, GymPrices>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, GymPrices>{};
    }
    final Map<String, GymPrices> out = <String, GymPrices>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((String gymId, dynamic row) {
          if (row is Map<String, dynamic>) {
            final Object? day = row['day'];
            final Object? month = row['month'];
            if (day is int && month is int) {
              out[gymId] = GymPrices(dayPrice: day, monthPrice: month);
            }
          }
        });
      }
    } on FormatException {
      return <String, GymPrices>{};
    }
    return out;
  }

  Future<GymPrices?> read(String gymId) async {
    final Map<String, GymPrices> all = await _readAll();
    return all[gymId];
  }

  Future<void> write(String gymId, GymPrices prices) => _serial(() async {
        final Map<String, GymPrices> all = await _readAll();
        all[gymId] = prices;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _key,
          jsonEncode(<String, dynamic>{
            for (final MapEntry<String, GymPrices> e in all.entries)
              e.key: <String, int>{
                'day': e.value.dayPrice,
                'month': e.value.monthPrice,
              },
          }),
        );
      });
}

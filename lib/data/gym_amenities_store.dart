import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The amenities a gym says it has, kept on the device.
///
/// Same seam as the prices and offers stores: a record that would be
/// server-side in production, read through the client either way.
class GymAmenitiesStore {
  static const String _key = 'gymreach.gym.amenities.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, List<String>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, List<String>>{};
    }
    final Map<String, List<String>> out = <String, List<String>>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((String gymId, dynamic row) {
          if (row is List) {
            out[gymId] = <String>[
              for (final dynamic id in row)
                if (id is String) id,
            ];
          }
        });
      }
    } on FormatException {
      return <String, List<String>>{};
    }
    return out;
  }

  Future<List<String>?> read(String gymId) async {
    final Map<String, List<String>> all = await _readAll();
    return all[gymId];
  }

  Future<void> write(String gymId, List<String> ids) => _serial(() async {
        final Map<String, List<String>> all = await _readAll();
        all[gymId] = List<String>.of(ids);
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });
}

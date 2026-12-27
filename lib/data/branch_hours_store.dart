import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/branch_hours.dart';

/// The opening hours each branch set, kept on the device.
class BranchHoursStore {
  static const String _key = 'gymreach.gym.branchhours.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, Map<String, BranchHours>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, Map<String, BranchHours>>{};
    }
    final Map<String, Map<String, BranchHours>> out =
        <String, Map<String, BranchHours>>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((String gymId, dynamic branches) {
          if (branches is! Map<String, dynamic>) {
            return;
          }
          final Map<String, BranchHours> rows = <String, BranchHours>{};
          branches.forEach((String branchId, dynamic row) {
            if (row is! Map<String, dynamic>) {
              return;
            }
            final Object? open = row['open'];
            final Object? close = row['close'];
            if (open is! int || close is! int) {
              return;
            }
            rows[branchId] = BranchHours(
              branchId: branchId,
              menOpen: open,
              menClose: close,
              womenOpen:
                  row['womenOpen'] is int ? row['womenOpen'] as int : null,
              womenClose:
                  row['womenClose'] is int ? row['womenClose'] as int : null,
            );
          });
          out[gymId] = rows;
        });
      }
    } on FormatException {
      return <String, Map<String, BranchHours>>{};
    }
    return out;
  }

  Future<Map<String, BranchHours>> read(String gymId) async {
    final Map<String, Map<String, BranchHours>> all = await _readAll();
    return all[gymId] ?? <String, BranchHours>{};
  }

  Future<void> write(String gymId, BranchHours hours) => _serial(() async {
        final Map<String, Map<String, BranchHours>> all = await _readAll();
        final Map<String, BranchHours> rows =
            all[gymId] ?? <String, BranchHours>{};
        rows[hours.branchId] = hours;
        all[gymId] = rows;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _key,
          jsonEncode(<String, dynamic>{
            for (final MapEntry<String, Map<String, BranchHours>> e
                in all.entries)
              e.key: <String, Map<String, int?>>{
                for (final MapEntry<String, BranchHours> b in e.value.entries)
                  b.key: <String, int?>{
                    'open': b.value.menOpen,
                    'close': b.value.menClose,
                    'womenOpen': b.value.womenOpen,
                    'womenClose': b.value.womenClose,
                  },
              },
          }),
        );
      });
}

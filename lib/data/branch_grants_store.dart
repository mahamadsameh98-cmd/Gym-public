import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What each branch is allowed, on top of what the gym is allowed.
///
/// A branch can only narrow the gym's grant, never widen it: the effective
/// permission is the gym's grant AND the branch's. A missing row means the
/// branch adds no restriction of its own.
class BranchGrantsStore {
  static const String _key = 'gymreach.gym.branchgrants.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, Map<String, Map<String, bool>>>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, Map<String, Map<String, bool>>>{};
    }
    final Map<String, Map<String, Map<String, bool>>> out =
        <String, Map<String, Map<String, bool>>>{};
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        decoded.forEach((String gymId, dynamic branches) {
          if (branches is! Map<String, dynamic>) {
            return;
          }
          final Map<String, Map<String, bool>> rows =
              <String, Map<String, bool>>{};
          branches.forEach((String branchId, dynamic grants) {
            if (grants is! Map<String, dynamic>) {
              return;
            }
            rows[branchId] = <String, bool>{
              for (final MapEntry<String, dynamic> g in grants.entries)
                if (g.value is bool) g.key: g.value as bool,
            };
          });
          out[gymId] = rows;
        });
      }
    } on FormatException {
      return <String, Map<String, Map<String, bool>>>{};
    }
    return out;
  }

  Future<Map<String, Map<String, bool>>> read(String gymId) async {
    final Map<String, Map<String, Map<String, bool>>> all = await _readAll();
    return all[gymId] ?? <String, Map<String, bool>>{};
  }

  Future<void> write(String gymId, String branchId, Map<String, bool> grants) =>
      _serial(() async {
        final Map<String, Map<String, Map<String, bool>>> all =
            await _readAll();
        final Map<String, Map<String, bool>> branches =
            all[gymId] ?? <String, Map<String, bool>>{};
        branches[branchId] = Map<String, bool>.of(grants);
        all[gymId] = branches;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });
}

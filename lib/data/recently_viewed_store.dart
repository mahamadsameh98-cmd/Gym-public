import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The gyms this member has opened, most recent first.
///
/// Kept on the device, in the same place the rest of his own state lives. A gym
/// he looked at once is not a preference and is not sent anywhere: it is a
/// convenience, so the home page can offer him the way back to a page he was
/// already reading.
///
/// The list is short on purpose. Ten entries is a way back; a hundred is a
/// history nobody asked for.
abstract class RecentlyViewedStore {
  Future<List<String>> ids();

  Future<void> record(String gymId);
}

class PrefsRecentlyViewedStore implements RecentlyViewedStore {
  PrefsRecentlyViewedStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static const String key = 'recently_viewed_gyms_v1';
  static const int limit = 10;

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  @override
  Future<List<String>> ids() async {
    final SharedPreferences store = await _store;
    final String? raw = store.getString(key);
    if (raw == null || raw.isEmpty) {
      return <String>[];
    }
    return <String>[
      for (final dynamic id in jsonDecode(raw) as List<dynamic>) id as String,
    ];
  }

  @override
  Future<void> record(String gymId) async {
    final List<String> current = await ids();
    final List<String> next = <String>[
      gymId,
      for (final String id in current)
        if (id != gymId) id,
    ];
    final SharedPreferences store = await _store;
    await store.setString(
      key,
      jsonEncode(next.take(limit).toList()),
    );
  }
}

/// The same list, in memory: a test does not need a disk.
class MemoryRecentlyViewedStore implements RecentlyViewedStore {
  final List<String> _ids = <String>[];

  @override
  Future<List<String>> ids() async => <String>[..._ids];

  @override
  Future<void> record(String gymId) async {
    _ids
      ..removeWhere((String id) => id == gymId)
      ..insert(0, gymId);
    if (_ids.length > PrefsRecentlyViewedStore.limit) {
      _ids.removeRange(PrefsRecentlyViewedStore.limit, _ids.length);
    }
  }
}

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What he typed into the search box, most recent first.
///
/// Kept on the device and never sent anywhere: it is a convenience for the next
/// search, not a record of what he is interested in. Six entries, because a
/// list longer than that stops being a shortcut and becomes a history.
abstract class RecentSearchesStore {
  Future<List<String>> terms();

  Future<void> remember(String term);

  Future<void> forget();
}

class PrefsRecentSearchesStore implements RecentSearchesStore {
  PrefsRecentSearchesStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static const String key = 'recent_searches_v1';
  static const int limit = 6;

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  @override
  Future<List<String>> terms() async {
    final SharedPreferences store = await _store;
    final String? raw = store.getString(key);
    if (raw == null || raw.isEmpty) {
      return <String>[];
    }
    return <String>[
      for (final dynamic t in jsonDecode(raw) as List<dynamic>) t as String,
    ];
  }

  @override
  Future<void> remember(String term) async {
    final String clean = term.trim();
    if (clean.isEmpty) {
      return;
    }
    final List<String> current = await terms();
    final List<String> next = <String>[
      clean,
      for (final String t in current)
        if (t != clean) t,
    ];
    final SharedPreferences store = await _store;
    await store.setString(key, jsonEncode(next.take(limit).toList()));
  }

  @override
  Future<void> forget() async {
    final SharedPreferences store = await _store;
    await store.remove(key);
  }
}

/// The same list, in memory: a test does not need a disk.
class MemoryRecentSearchesStore implements RecentSearchesStore {
  final List<String> _terms = <String>[];

  @override
  Future<List<String>> terms() async => <String>[..._terms];

  @override
  Future<void> remember(String term) async {
    final String clean = term.trim();
    if (clean.isEmpty) {
      return;
    }
    _terms
      ..removeWhere((String t) => t == clean)
      ..insert(0, clean);
    if (_terms.length > PrefsRecentSearchesStore.limit) {
      _terms.removeRange(PrefsRecentSearchesStore.limit, _terms.length);
    }
  }

  @override
  Future<void> forget() async => _terms.clear();
}

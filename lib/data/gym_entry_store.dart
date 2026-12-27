import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_entry.dart';

/// The gym's entry log, per gym.
///
/// The only writer is the Scan tab: an entry exists because a code was read at
/// the door, never because a screen wanted a figure to show.
abstract class GymEntryStore {
  Future<List<GymEntry>> read(String gymId);

  Future<void> add(String gymId, GymEntry entry);
}

class MemoryGymEntryStore implements GymEntryStore {
  final Map<String, List<GymEntry>> rows = <String, List<GymEntry>>{};

  @override
  Future<List<GymEntry>> read(String gymId) async =>
      List<GymEntry>.of(rows[gymId] ?? const <GymEntry>[]);

  @override
  Future<void> add(String gymId, GymEntry entry) async =>
      (rows[gymId] ??= <GymEntry>[]).add(entry);
}

class PrefsGymEntryStore implements GymEntryStore {
  static const String _key = 'gymreach.gym.entries.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Map<String, dynamic>> _all() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(_key);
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
  Future<List<GymEntry>> read(String gymId) async {
    final Map<String, dynamic> all = await _all();
    final Object? list = all[gymId];
    if (list is! List) {
      return <GymEntry>[];
    }
    final List<GymEntry> out = <GymEntry>[];
    for (final Object? row in list) {
      final GymEntry? e = GymEntry.fromJson(row);
      if (e != null) {
        out.add(e);
      }
    }
    out.sort((GymEntry a, GymEntry b) => b.at.compareTo(a.at));
    return out;
  }

  @override
  Future<void> add(String gymId, GymEntry entry) async {
    final Map<String, dynamic> all = await _all();
    final Object? list = all[gymId];
    final List<Object?> rows = list is List ? List<Object?>.of(list) : <Object?>[];
    rows.add(entry.toJson());
    all[gymId] = rows;
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}

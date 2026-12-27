import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/inbody.dart';

/// The member's own weigh-ins, on his device.
///
/// One list per member, oldest first, and nothing else writes to it: a record
/// reaches this store only from the confirmation screen, after the member has
/// seen the numbers.
abstract class InBodyStore {
  Future<List<InBodyReading>> read(String memberId);

  Future<void> add(InBodyReading reading);

  /// Forgets every weigh-in this member has. The member's own action.
  Future<void> clear(String memberId);
}

class MemoryInBodyStore implements InBodyStore {
  final Map<String, List<InBodyReading>> rows =
      <String, List<InBodyReading>>{};

  @override
  Future<List<InBodyReading>> read(String memberId) async =>
      List<InBodyReading>.of(rows[memberId] ?? const <InBodyReading>[]);

  @override
  Future<void> add(InBodyReading reading) async =>
      (rows[reading.memberId] ??= <InBodyReading>[]).add(reading);

  @override
  Future<void> clear(String memberId) async => rows.remove(memberId);
}

class PrefsInBodyStore implements InBodyStore {
  static const String _key = 'gymreach.inbody.readings.v1';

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
  Future<List<InBodyReading>> read(String memberId) async {
    final Map<String, dynamic> all = await _all();
    final Object? list = all[memberId];
    if (list is! List) {
      return <InBodyReading>[];
    }
    final List<InBodyReading> out = <InBodyReading>[];
    for (final Object? row in list) {
      final InBodyReading? reading = InBodyReading.fromJson(memberId, row);
      if (reading != null) {
        out.add(reading);
      }
    }
    out.sort((InBodyReading a, InBodyReading b) => a.at.compareTo(b.at));
    return out;
  }

  @override
  Future<void> add(InBodyReading reading) async {
    final Map<String, dynamic> all = await _all();
    final Object? list = all[reading.memberId];
    final List<Object?> rows = list is List ? List<Object?>.of(list) : <Object?>[];
    rows.add(reading.toJson());
    all[reading.memberId] = rows;
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }

  @override
  Future<void> clear(String memberId) async {
    final Map<String, dynamic> all = await _all();
    all.remove(memberId);
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Who the member wants his readings to reach, and how often.
///
/// It holds his choice, not a delivery: sending is always his tap. The
/// frequency is kept so the app can honour it later and say plainly what is
/// running today, rather than pretending a schedule exists.
enum InBodyCadence {
  onDemand('مع كل قراية'),
  once('مرة واحدة بس');

  const InBodyCadence(this.label);

  final String label;
}

class InBodyShareChoice {
  const InBodyShareChoice({
    this.providerIds = const <String>[],
    this.cadence = InBodyCadence.onDemand,
  });

  /// The providers he picked, by id. Empty means he has not chosen yet.
  final List<String> providerIds;
  final InBodyCadence cadence;

  bool get isEmpty => providerIds.isEmpty;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'providers': providerIds,
        'cadence': cadence.name,
      };

  static InBodyShareChoice fromJson(Object? json) {
    if (json is! Map) {
      return const InBodyShareChoice();
    }
    final Object? providers = json['providers'];
    final Object? cadence = json['cadence'];
    return InBodyShareChoice(
      providerIds: providers is List
          ? providers.whereType<String>().toList()
          : const <String>[],
      cadence: InBodyCadence.values.firstWhere(
        (InBodyCadence c) => c.name == cadence,
        orElse: () => InBodyCadence.onDemand,
      ),
    );
  }
}

abstract class InBodyShareStore {
  Future<InBodyShareChoice> read(String memberId);

  Future<void> write(String memberId, InBodyShareChoice choice);
}

class MemoryInBodyShareStore implements InBodyShareStore {
  final Map<String, InBodyShareChoice> rows = <String, InBodyShareChoice>{};

  @override
  Future<InBodyShareChoice> read(String memberId) async =>
      rows[memberId] ?? const InBodyShareChoice();

  @override
  Future<void> write(String memberId, InBodyShareChoice choice) async =>
      rows[memberId] = choice;
}

class PrefsInBodyShareStore implements InBodyShareStore {
  static const String _key = 'gymreach.inbody.share.v1';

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
  Future<InBodyShareChoice> read(String memberId) async {
    final Map<String, dynamic> all = await _all();
    return InBodyShareChoice.fromJson(all[memberId]);
  }

  @override
  Future<void> write(String memberId, InBodyShareChoice choice) async {
    final Map<String, dynamic> all = await _all();
    all[memberId] = choice.toJson();
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}

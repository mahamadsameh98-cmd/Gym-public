import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/exercise_catalog.dart';
import 'gym_equipment_store.dart';

/// A machine the member added himself.
///
/// Inside «تقدّمي» he does what a gym owner does on his board: types the name
/// in his own words, files it under the muscles it works, and photographs it in
/// his gym so the card is the machine he was standing at. The library is one
/// way in, never the only way.
///
/// His machines are his: they live here, not on the gym's board, and the gym
/// never sees them. A machine he took from his gym's board keeps a link to that
/// row, so the same physical machine does not end up on his list twice.
///
/// [logId] is the key his weight log uses. Library exercises are keyed by the
/// library's own positive id, so a machine of his own takes a negative one:
/// both are ints in the same log, and neither can collide with the other.
class MemberMachine {
  const MemberMachine({
    required this.id,
    required this.memberId,
    required this.name,
    required this.groups,
    required this.load,
    required this.logId,
    required this.addedAt,
    this.exerciseId,
    this.photoPath,
  });

  final String id;
  final String memberId;
  final String name;
  final List<ExerciseGroup> groups;
  final LiftLoad load;

  /// The int his log is keyed by. Always negative: the library's ids are
  /// positive, so the two spaces cannot meet.
  final int logId;

  /// The library exercise behind it, when he picked one.
  final int? exerciseId;

  final String? photoPath;
  final DateTime addedAt;

  MemberMachine copyWith({
    String? name,
    List<ExerciseGroup>? groups,
    LiftLoad? load,
    String? photoPath,
    bool clearPhoto = false,
    int? exerciseId,
  }) =>
      MemberMachine(
        id: id,
        memberId: memberId,
        name: name ?? this.name,
        groups: groups ?? this.groups,
        load: load ?? this.load,
        logId: logId,
        exerciseId: exerciseId ?? this.exerciseId,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        addedAt: addedAt,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'memberId': memberId,
        'name': name,
        'groups': <String>[for (final ExerciseGroup g in groups) g.key],
        'load': load.name,
        'logId': logId,
        'exerciseId': exerciseId,
        'photoPath': photoPath,
        'addedAt': addedAt.toIso8601String(),
      };

  static MemberMachine? fromJson(Map<String, dynamic> json) {
    final Object? groups = json['groups'];
    final Object? logId = json['logId'];
    if (groups is! List || logId is! num) {
      return null;
    }
    final List<ExerciseGroup> parsed = <ExerciseGroup>[
      for (final dynamic key in groups)
        if (key is String)
          for (final ExerciseGroup g in ExerciseGroup.values)
            if (g.key == key) g,
    ];
    if (parsed.isEmpty) {
      return null;
    }
    final Object? rawExercise = json['exerciseId'];
    LiftLoad load = LiftLoad.stack;
    for (final LiftLoad l in LiftLoad.values) {
      if (l.name == json['load']) {
        load = l;
      }
    }
    return MemberMachine(
      id: (json['id'] as String?) ?? '',
      memberId: (json['memberId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      groups: parsed,
      load: load,
      logId: logId.toInt(),
      exerciseId: rawExercise is num ? rawExercise.toInt() : null,
      photoPath: json['photoPath'] as String?,
      addedAt: DateTime.tryParse((json['addedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Where a member's own machines live, on the device for now.
abstract class MemberMachineStore {
  Future<List<MemberMachine>> list(String memberId);

  /// Adds a machine he named. The same machine twice stays one entry: the same
  /// library exercise, or the same typed name, merges into the record he
  /// already has.
  Future<List<MemberMachine>> add(
    String memberId, {
    required String name,
    required List<ExerciseGroup> groups,
    LiftLoad load = LiftLoad.stack,
    int? exerciseId,
    String? photoPath,
    DateTime? now,
  });

  Future<List<MemberMachine>> rename(String memberId, String id, String name);

  Future<List<MemberMachine>> setGroups(
      String memberId, String id, List<ExerciseGroup> groups);

  Future<List<MemberMachine>> setLoad(
      String memberId, String id, LiftLoad load);

  Future<List<MemberMachine>> setPhoto(
      String memberId, String id, String? path);

  Future<List<MemberMachine>> remove(String memberId, String id);

  /// The machine behind a log id, when the log id belongs to one of his.
  Future<MemberMachine?> byLogId(String memberId, int logId);
}

class PrefsMemberMachineStore implements MemberMachineStore {
  PrefsMemberMachineStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String keyFor(String memberId) => 'member_machines_v1:$memberId';

  static int _counter = 0;

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<List<MemberMachine>> _read(
      SharedPreferences prefs, String memberId) async {
    final String? raw = prefs.getString(keyFor(memberId));
    if (raw == null || raw.isEmpty) {
      return <MemberMachine>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <MemberMachine>[];
      }
      return <MemberMachine>[
        for (final dynamic row in decoded)
          if (row is Map<String, dynamic>)
            if (MemberMachine.fromJson(row) != null)
              MemberMachine.fromJson(row)!,
      ];
    } on Object {
      return <MemberMachine>[];
    }
  }

  Future<void> _write(
      SharedPreferences prefs, String memberId, List<MemberMachine> rows) async {
    await prefs.setString(
      keyFor(memberId),
      jsonEncode(<Map<String, dynamic>>[
        for (final MemberMachine row in rows) row.toJson(),
      ]),
    );
  }

  /// A free negative id, one below the lowest in use.
  int _nextLogId(List<MemberMachine> rows) {
    int lowest = 0;
    for (final MemberMachine row in rows) {
      if (row.logId < lowest) {
        lowest = row.logId;
      }
    }
    return lowest - 1;
  }

  int _indexOf(List<MemberMachine> rows,
      {required String typed, int? exerciseId, String? id}) {
    return rows.indexWhere((MemberMachine e) =>
        (id != null && e.id == id) ||
        (exerciseId != null && e.exerciseId == exerciseId) ||
        (typed.isNotEmpty && GymEquipment.nameKey(e.name) == typed));
  }

  @override
  Future<List<MemberMachine>> list(String memberId) async {
    final SharedPreferences prefs = await _store;
    return _read(prefs, memberId);
  }

  @override
  Future<List<MemberMachine>> add(
    String memberId, {
    required String name,
    required List<ExerciseGroup> groups,
    LiftLoad load = LiftLoad.stack,
    int? exerciseId,
    String? photoPath,
    DateTime? now,
  }) async {
    final SharedPreferences prefs = await _store;
    final List<MemberMachine> rows = await _read(prefs, memberId);
    final String typed = GymEquipment.nameKey(name);
    final int existing =
        _indexOf(rows, typed: typed, exerciseId: exerciseId);
    if (existing >= 0) {
      final Set<ExerciseGroup> merged = <ExerciseGroup>{
        ...rows[existing].groups,
        ...groups,
      };
      rows[existing] = rows[existing].copyWith(
        name: rows[existing].name.trim().isEmpty ? name.trim() : null,
        groups: merged.toList(growable: false),
        photoPath: photoPath ?? rows[existing].photoPath,
        // The row he already had is the one that keeps going, and it learns
        // that it is this board machine so the picker stops offering it again.
        exerciseId: exerciseId,
      );
      await _write(prefs, memberId, rows);
      return rows;
    }
    final DateTime when = now ?? DateTime.now();
    rows.add(MemberMachine(
      id: 'mm-${when.microsecondsSinceEpoch}-${_counter++}',
      memberId: memberId,
      name: name.trim(),
      groups: groups,
      load: load,
      logId: _nextLogId(rows),
      exerciseId: exerciseId,
      photoPath: photoPath,
      addedAt: when,
    ));
    await _write(prefs, memberId, rows);
    return rows;
  }

  @override
  Future<List<MemberMachine>> rename(
      String memberId, String id, String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return list(memberId);
    }
    final SharedPreferences prefs = await _store;
    final List<MemberMachine> rows = await _read(prefs, memberId);
    final int index = rows.indexWhere((MemberMachine e) => e.id == id);
    if (index >= 0) {
      rows[index] = rows[index].copyWith(name: trimmed);
      await _write(prefs, memberId, rows);
    }
    return rows;
  }

  @override
  Future<List<MemberMachine>> setGroups(
      String memberId, String id, List<ExerciseGroup> groups) async {
    final SharedPreferences prefs = await _store;
    final List<MemberMachine> rows = await _read(prefs, memberId);
    final int index = rows.indexWhere((MemberMachine e) => e.id == id);
    if (index >= 0 && groups.isNotEmpty) {
      rows[index] = rows[index].copyWith(groups: groups);
      await _write(prefs, memberId, rows);
    }
    return rows;
  }

  @override
  Future<List<MemberMachine>> setLoad(
      String memberId, String id, LiftLoad load) async {
    final SharedPreferences prefs = await _store;
    final List<MemberMachine> rows = await _read(prefs, memberId);
    final int index = rows.indexWhere((MemberMachine e) => e.id == id);
    if (index >= 0) {
      rows[index] = rows[index].copyWith(load: load);
      await _write(prefs, memberId, rows);
    }
    return rows;
  }

  @override
  Future<List<MemberMachine>> setPhoto(
      String memberId, String id, String? path) async {
    final SharedPreferences prefs = await _store;
    final List<MemberMachine> rows = await _read(prefs, memberId);
    final int index = rows.indexWhere((MemberMachine e) => e.id == id);
    if (index >= 0) {
      rows[index] =
          rows[index].copyWith(photoPath: path, clearPhoto: path == null);
      await _write(prefs, memberId, rows);
    }
    return rows;
  }

  @override
  Future<List<MemberMachine>> remove(String memberId, String id) async {
    final SharedPreferences prefs = await _store;
    final List<MemberMachine> rows = <MemberMachine>[
      for (final MemberMachine e in await _read(prefs, memberId))
        if (e.id != id) e,
    ];
    await _write(prefs, memberId, rows);
    return rows;
  }

  @override
  Future<MemberMachine?> byLogId(String memberId, int logId) async {
    for (final MemberMachine row in await list(memberId)) {
      if (row.logId == logId) {
        return row;
      }
    }
    return null;
  }
}

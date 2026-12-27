import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/exercise_catalog.dart';

/// One piece of equipment a gym says it has.
///
/// The machine is the owner's: he types its name in his own language, files it
/// under the muscles it works, and photographs it in his gym. A library
/// exercise is an optional link, not a requirement — a machine he named himself
/// is a real machine on the board, not a lesser one. The link is what lets a
/// member's log attach to a known exercise without asking him to retype it.
///
/// One record can sit under several muscle groups — a bench is chest and arms
/// and shoulders — and it is still one record: the groups are a list on the
/// item, not a copy of it. Renaming never changes the id, so anything already
/// pointing at the machine keeps pointing at it.
class GymEquipment {
  const GymEquipment({
    required this.id,
    required this.gymId,
    required this.name,
    required this.groups,
    required this.load,
    required this.addedAt,
    this.exerciseId,
    this.photoPath,
  });

  final String id;
  final String gymId;

  /// What the owner calls it, in his own words. Empty only on a record written
  /// before names existed; the screen then falls back to the linked exercise.
  final String name;

  /// Every section it belongs to. Never empty: an item with no section is not
  /// browsable, and the owner picks at least one when he adds it.
  final List<ExerciseGroup> groups;

  /// How a number on this machine reads: per hand, plates added, the stack's
  /// own weight, or bodyweight. The label travels with every log, because a
  /// number means nothing without it.
  final LiftLoad load;

  /// The library exercise behind it, when the owner picked one.
  final int? exerciseId;

  /// The owner's own photo of the machine in his gym. Null until he takes one.
  final String? photoPath;

  final DateTime addedAt;

  GymEquipment copyWith({
    String? name,
    int? exerciseId,
    List<ExerciseGroup>? groups,
    LiftLoad? load,
    String? photoPath,
    bool clearPhoto = false,
  }) =>
      GymEquipment(
        id: id,
        gymId: gymId,
        name: name ?? this.name,
        exerciseId: exerciseId ?? this.exerciseId,
        groups: groups ?? this.groups,
        load: load ?? this.load,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        addedAt: addedAt,
      );

  /// The name without case or spacing noise, for spotting the same machine
  /// typed twice. Arabic and English are both kept exactly as typed.
  static String nameKey(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'name': name,
        'exerciseId': exerciseId,
        'groups': <String>[for (final ExerciseGroup g in groups) g.key],
        'load': load.name,
        'photoPath': photoPath,
        'addedAt': addedAt.toIso8601String(),
      };

  /// The stored convention, or the machine's own default when the row predates
  /// the field: a gym machine is a stack until its owner says otherwise.
  static LiftLoad _loadFrom(Object? raw) {
    for (final LiftLoad l in LiftLoad.values) {
      if (l.name == raw) {
        return l;
      }
    }
    return LiftLoad.stack;
  }

  static GymEquipment? fromJson(Map<String, dynamic> json) {
    final Object? groups = json['groups'];
    if (groups is! List) {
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
    final Object? rawLoad = json['load'];
    return GymEquipment(
      id: (json['id'] as String?) ?? '',
      gymId: (json['gymId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      exerciseId: rawExercise is num ? rawExercise.toInt() : null,
      groups: parsed,
      load: _loadFrom(rawLoad),
      photoPath: json['photoPath'] as String?,
      addedAt: DateTime.tryParse((json['addedAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Whether a gym's board is shown to everyone who opens its page.
///
/// Settled on 25 Dec 2026 (Telegram 247592166): the gym's equipment section is
/// the one thing that is uploaded and shown, so it is public. A member's own
/// machines stay on his device and are never shown to anyone else. The switch
/// stays because it is the whole rule in one place.
const bool gymEquipmentVisibleToMembers = true;

/// Where a gym's equipment lives.
///
/// The same seam as the rest: an interface with a device store behind it, so
/// the server version drops in without a screen changing. Writing here is the
/// owner's job and is gated where the owner is gated; reading it is what the
/// public profile and a subscriber's picker do.
abstract class GymEquipmentStore {
  /// Everything this gym has, in the order it was added.
  Future<List<GymEquipment>> list(String gymId);

  /// Adds a machine. The same machine twice is the same machine: a second call
  /// with the same name, or with the same linked library exercise, merges its
  /// sections into the existing record rather than creating a duplicate.
  Future<List<GymEquipment>> add(
    String gymId, {
    required String name,
    required List<ExerciseGroup> groups,
    LiftLoad load = LiftLoad.stack,
    int? exerciseId,
    String? photoPath,
    DateTime? now,
  });

  /// Renames a machine. Its id does not change.
  Future<List<GymEquipment>> rename(String gymId, String id, String name);

  Future<List<GymEquipment>> setGroups(
      String gymId, String id, List<ExerciseGroup> groups);

  Future<List<GymEquipment>> setLoad(String gymId, String id, LiftLoad load);

  Future<List<GymEquipment>> setPhoto(String gymId, String id, String? path);

  Future<List<GymEquipment>> remove(String gymId, String id);
}

class PrefsGymEquipmentStore implements GymEquipmentStore {
  PrefsGymEquipmentStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String keyFor(String gymId) => 'gym_equipment_v1:$gymId';

  static int _counter = 0;

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<List<GymEquipment>> _read(SharedPreferences prefs, String gymId) async {
    final String? raw = prefs.getString(keyFor(gymId));
    if (raw == null || raw.isEmpty) {
      return <GymEquipment>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <GymEquipment>[];
      }
      return <GymEquipment>[
        for (final dynamic row in decoded)
          if (row is Map<String, dynamic>)
            if (GymEquipment.fromJson(row) != null) GymEquipment.fromJson(row)!,
      ];
    } on Object {
      return <GymEquipment>[];
    }
  }

  Future<void> _write(
      SharedPreferences prefs, String gymId, List<GymEquipment> rows) async {
    await prefs.setString(
      keyFor(gymId),
      jsonEncode(<Map<String, dynamic>>[
        for (final GymEquipment row in rows) row.toJson(),
      ]),
    );
  }

  @override
  Future<List<GymEquipment>> list(String gymId) async {
    final SharedPreferences prefs = await _store;
    return _read(prefs, gymId);
  }

  @override
  Future<List<GymEquipment>> add(
    String gymId, {
    required String name,
    required List<ExerciseGroup> groups,
    LiftLoad load = LiftLoad.stack,
    int? exerciseId,
    String? photoPath,
    DateTime? now,
  }) async {
    final SharedPreferences prefs = await _store;
    final List<GymEquipment> rows = await _read(prefs, gymId);
    final String typed = GymEquipment.nameKey(name);
    final int existing = rows.indexWhere((GymEquipment e) =>
        (exerciseId != null && e.exerciseId == exerciseId) ||
        GymEquipment.nameKey(e.name) == typed);
    if (existing >= 0) {
      // The same machine, already on the board: its sections are merged rather
      // than a second row created.
      final Set<ExerciseGroup> merged = <ExerciseGroup>{
        ...rows[existing].groups,
        ...groups,
      };
      rows[existing] = rows[existing].copyWith(
        name: rows[existing].name.trim().isEmpty ? name.trim() : null,
        groups: merged.toList(growable: false),
        photoPath: photoPath ?? rows[existing].photoPath,
      );
      await _write(prefs, gymId, rows);
      return rows;
    }
    final DateTime when = now ?? DateTime.now();
    rows.add(GymEquipment(
      id: 'equip-${when.microsecondsSinceEpoch}-${_counter++}',
      gymId: gymId,
      name: name.trim(),
      exerciseId: exerciseId,
      groups: groups,
      load: load,
      photoPath: photoPath,
      addedAt: when,
    ));
    await _write(prefs, gymId, rows);
    return rows;
  }

  @override
  Future<List<GymEquipment>> rename(
      String gymId, String id, String name) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return list(gymId);
    }
    final SharedPreferences prefs = await _store;
    final List<GymEquipment> rows = await _read(prefs, gymId);
    final int index = rows.indexWhere((GymEquipment e) => e.id == id);
    if (index >= 0) {
      rows[index] = rows[index].copyWith(name: trimmed);
      await _write(prefs, gymId, rows);
    }
    return rows;
  }

  @override
  Future<List<GymEquipment>> setGroups(
      String gymId, String id, List<ExerciseGroup> groups) async {
    final SharedPreferences prefs = await _store;
    final List<GymEquipment> rows = await _read(prefs, gymId);
    final int index = rows.indexWhere((GymEquipment e) => e.id == id);
    if (index >= 0 && groups.isNotEmpty) {
      rows[index] = rows[index].copyWith(groups: groups);
      await _write(prefs, gymId, rows);
    }
    return rows;
  }

  @override
  Future<List<GymEquipment>> setLoad(
      String gymId, String id, LiftLoad load) async {
    final SharedPreferences prefs = await _store;
    final List<GymEquipment> rows = await _read(prefs, gymId);
    final int index = rows.indexWhere((GymEquipment e) => e.id == id);
    if (index >= 0) {
      rows[index] = rows[index].copyWith(load: load);
      await _write(prefs, gymId, rows);
    }
    return rows;
  }

  @override
  Future<List<GymEquipment>> setPhoto(
      String gymId, String id, String? path) async {
    final SharedPreferences prefs = await _store;
    final List<GymEquipment> rows = await _read(prefs, gymId);
    final int index = rows.indexWhere((GymEquipment e) => e.id == id);
    if (index >= 0) {
      rows[index] =
          rows[index].copyWith(photoPath: path, clearPhoto: path == null);
      await _write(prefs, gymId, rows);
    }
    return rows;
  }

  @override
  Future<List<GymEquipment>> remove(String gymId, String id) async {
    final SharedPreferences prefs = await _store;
    final List<GymEquipment> rows = <GymEquipment>[
      for (final GymEquipment e in await _read(prefs, gymId))
        if (e.id != id) e,
    ];
    await _write(prefs, gymId, rows);
    return rows;
  }
}

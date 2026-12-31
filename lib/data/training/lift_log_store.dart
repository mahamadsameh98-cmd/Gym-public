import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/exercise_catalog.dart';
import '../../models/lift_log.dart';

/// Where a member's chosen exercises and his weight records live.
///
/// The same seam as the workout session store: no screen reads or writes a
/// record through anything else, so a Firestore version drops in behind these
/// methods without a screen changing. Nothing here needs a gym, a subscription
/// or a network: the selection and the records are his.
abstract class LiftLogStore {
  /// The exercise ids he chose, as the library knows them.
  Future<Set<int>> selected(String memberId);

  Future<Set<int>> select(String memberId, int exerciseId);

  /// Takes an exercise off his list. Its records stay: removing a row from the
  /// list is not the same as throwing the history away.
  Future<Set<int>> unselect(String memberId, int exerciseId);

  /// Every record, newest day first, narrowed to one exercise when asked.
  Future<List<LiftEntry>> entries(String memberId, {int? exerciseId});

  Future<LiftEntry> log(
    String memberId, {
    required int exerciseId,
    required String exerciseName,
    required LiftLoad load,
    required double? weightKg,
    required int sets,
    required int reps,
    required DateTime at,
    String? note,
    DateTime? now,
  });

  /// Corrects a record that already exists. Null when the id is not his,
  /// rather than a new record behind his back.
  Future<LiftEntry?> correct(
    String memberId, {
    required String entryId,
    required double? weightKg,
    required int sets,
    required int reps,
    DateTime? at,
    String? note,
    DateTime? now,
  });

  Future<void> deleteEntry(String memberId, String entryId);

  /// Puts the photo of the machine on a row that already exists.
  ///
  /// The path is a file on this device. Null when the row is not his, rather
  /// than a photo attached to somebody else's record.
  Future<LiftEntry?> attachPhoto(
    String memberId,
    String entryId,
    String? photoPath,
  );
}

class PrefsLiftLogStore implements LiftLogStore {
  PrefsLiftLogStore([SharedPreferences? prefs]) : _prefs = prefs;

  final SharedPreferences? _prefs;

  static String selectedKey(String memberId) => 'lift_selected_v1:$memberId';

  static String entriesKey(String memberId) => 'lift_entries_v1:$memberId';

  Future<SharedPreferences> get _store async =>
      _prefs ?? await SharedPreferences.getInstance();

  Future<Set<int>> _readSelected(SharedPreferences prefs, String memberId) async {
    final String? raw = prefs.getString(selectedKey(memberId));
    if (raw == null || raw.isEmpty) {
      return <int>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <int>{};
      }
      return <int>{
        for (final dynamic row in decoded)
          if (row is num) row.toInt(),
      };
    } on Object {
      return <int>{};
    }
  }

  Future<void> _writeSelected(
      SharedPreferences prefs, String memberId, Set<int> ids) async {
    await prefs.setString(selectedKey(memberId), jsonEncode(ids.toList()));
  }

  Future<List<LiftEntry>> _readEntries(
      SharedPreferences prefs, String memberId) async {
    final String? raw = prefs.getString(entriesKey(memberId));
    if (raw == null || raw.isEmpty) {
      return <LiftEntry>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <LiftEntry>[];
      }
      return <LiftEntry>[
        for (final dynamic row in decoded)
          if (row is Map<String, dynamic>) LiftEntry.fromJson(row),
      ];
    } on Object {
      // A value written by an older build, or half-written: an empty history is
      // better than a screen that will not open.
      return <LiftEntry>[];
    }
  }

  Future<void> _writeEntries(
      SharedPreferences prefs, String memberId, List<LiftEntry> rows) async {
    await prefs.setString(
      entriesKey(memberId),
      jsonEncode(<Map<String, dynamic>>[
        for (final LiftEntry row in rows) row.toJson(),
      ]),
    );
  }

  @override
  Future<Set<int>> selected(String memberId) async {
    final SharedPreferences prefs = await _store;
    return _readSelected(prefs, memberId);
  }

  @override
  Future<Set<int>> select(String memberId, int exerciseId) async {
    final SharedPreferences prefs = await _store;
    final Set<int> next = <int>{...await _readSelected(prefs, memberId)};
    next.add(exerciseId);
    await _writeSelected(prefs, memberId, next);
    return next;
  }

  @override
  Future<Set<int>> unselect(String memberId, int exerciseId) async {
    final SharedPreferences prefs = await _store;
    final Set<int> next = <int>{...await _readSelected(prefs, memberId)}
      ..remove(exerciseId);
    await _writeSelected(prefs, memberId, next);
    return next;
  }

  @override
  Future<List<LiftEntry>> entries(String memberId, {int? exerciseId}) async {
    final SharedPreferences prefs = await _store;
    final List<LiftEntry> out = <LiftEntry>[
      for (final LiftEntry row in await _readEntries(prefs, memberId))
        if (exerciseId == null || row.exerciseId == exerciseId) row,
    ];
    out.sort((LiftEntry a, LiftEntry b) {
      final int byDay = b.at.compareTo(a.at);
      return byDay != 0 ? byDay : b.recordedAt.compareTo(a.recordedAt);
    });
    return out;
  }

  @override
  Future<LiftEntry> log(
    String memberId, {
    required int exerciseId,
    required String exerciseName,
    required LiftLoad load,
    required double? weightKg,
    required int sets,
    required int reps,
    required DateTime at,
    String? note,
    DateTime? now,
  }) async {
    final SharedPreferences prefs = await _store;
    final DateTime when = now ?? DateTime.now();
    final LiftEntry entry = LiftEntry(
      id: 'lift-${when.microsecondsSinceEpoch}-${_counter++}',
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      load: load,
      weightKg: weightKg,
      sets: sets,
      reps: reps,
      at: at,
      recordedAt: when,
      note: note,
    );
    final List<LiftEntry> rows = await _readEntries(prefs, memberId);
    await _writeEntries(prefs, memberId, <LiftEntry>[...rows, entry]);
    return entry;
  }

  @override
  Future<LiftEntry?> correct(
    String memberId, {
    required String entryId,
    required double? weightKg,
    required int sets,
    required int reps,
    DateTime? at,
    String? note,
    DateTime? now,
  }) async {
    final SharedPreferences prefs = await _store;
    final List<LiftEntry> rows = await _readEntries(prefs, memberId);
    final int index = rows.indexWhere((LiftEntry r) => r.id == entryId);
    if (index < 0) {
      return null;
    }
    final LiftEntry fixed = rows[index].corrected(
      weightKg: weightKg,
      sets: sets,
      reps: reps,
      at: at,
      note: note,
      now: now,
    );
    rows[index] = fixed;
    await _writeEntries(prefs, memberId, rows);
    return fixed;
  }

  @override
  Future<void> deleteEntry(String memberId, String entryId) async {
    final SharedPreferences prefs = await _store;
    final List<LiftEntry> rows = await _readEntries(prefs, memberId);
    await _writeEntries(prefs, memberId, <LiftEntry>[
      for (final LiftEntry row in rows)
        if (row.id != entryId) row,
    ]);
  }

  @override
  Future<LiftEntry?> attachPhoto(
    String memberId,
    String entryId,
    String? photoPath,
  ) async {
    final SharedPreferences prefs = await _store;
    final List<LiftEntry> rows = await _readEntries(prefs, memberId);
    final int index = rows.indexWhere((LiftEntry r) => r.id == entryId);
    if (index < 0) {
      return null;
    }
    final LiftEntry row = rows[index];
    final LiftEntry withPhoto = LiftEntry(
      id: row.id,
      exerciseId: row.exerciseId,
      exerciseName: row.exerciseName,
      load: row.load,
      weightKg: row.weightKg,
      sets: row.sets,
      reps: row.reps,
      at: row.at,
      recordedAt: row.recordedAt,
      note: row.note,
      editedAt: row.editedAt,
      replacedWeightKg: row.replacedWeightKg,
      corrections: row.corrections,
      state: row.state,
      photoPath: photoPath,
    );
    rows[index] = withPhoto;
    await _writeEntries(prefs, memberId, rows);
    return withPhoto;
  }

  /// Two records made in the same microsecond still get different ids.
  static int _counter = 0;
}

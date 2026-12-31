import 'exercise_catalog.dart';

/// One record of a weight he lifted on one exercise.
///
/// Two rules live here rather than in the screens:
///
/// * A new record is a new row. It keeps its own day and never overwrites the
///   one before it.
/// * A correction changes a row that already exists. It keeps the row's place
///   in the history, remembers the number it replaced, and says so.
///
/// The load convention is copied onto the record, not read back from the
/// library later: a per-hand dumbbell number and a bar's plates are different
/// quantities, and a record has to keep saying which one it is even if the
/// library's equipment tags change.
/// Whether a record has reached the server yet.
///
/// Nothing uploads today: the log is the device's, by design, and the member
/// asked for a log that works in a gym with no signal, not for a copy on a
/// server. The field is here from the start anyway, so the day an upload
/// exists it is a new value on a row that already carries its own id and the
/// moment it was recorded, and not a migration of every row the member has.
///
/// * [local]   written on this device and meant to stay here.
/// * [pending] written here and waiting to go up.
/// * [synced]  the server has it.
enum LiftEntryState { local, pending, synced }

class LiftEntry {
  const LiftEntry({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.load,
    required this.weightKg,
    required this.sets,
    required this.reps,
    required this.at,
    required this.recordedAt,
    this.note,
    this.editedAt,
    this.replacedWeightKg,
    this.corrections = 0,
    this.state = LiftEntryState.local,
    this.photoPath,
  });

  final String id;
  final int exerciseId;

  /// The name as it read when he recorded it, so an old row is still legible
  /// if the library's Arabic name is edited later.
  final String exerciseName;

  final LiftLoad load;

  /// Kilograms. Null for a bodyweight exercise with no added weight.
  final double? weightKg;

  final int sets;
  final int reps;

  /// The day he lifted it.
  final DateTime at;
  final DateTime recordedAt;
  final String? note;

  final DateTime? editedAt;

  /// The weight this row held before the most recent correction.
  final double? replacedWeightKg;
  final int corrections;

  /// Whether this row has reached the server. [LiftEntryState.local] until an
  /// upload exists.
  final LiftEntryState state;

  /// The photo of the machine, as a file on this device.
  ///
  /// A path, not a URL: the picture is taken in the gym and stays with the
  /// row. A row is complete and usable with its photo never leaving the
  /// phone, and a path that no longer resolves costs the picture, not the
  /// record.
  final String? photoPath;

  bool get wasCorrected => editedAt != null;

  bool get isBodyweightOnly => load == LiftLoad.bodyweight && weightKg == null;

  /// How this record's number should be read. A bodyweight record with no
  /// added weight has no number, so it says so rather than showing a zero.
  String get loadLabel => isBodyweightOnly ? 'وزن الجسم' : load.short;

  LiftEntry corrected({
    required double? weightKg,
    required int sets,
    required int reps,
    DateTime? at,
    String? note,
    DateTime? now,
  }) =>
      LiftEntry(
        id: id,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        load: load,
        weightKg: weightKg,
        sets: sets,
        reps: reps,
        at: at ?? this.at,
        recordedAt: recordedAt,
        note: note ?? this.note,
        editedAt: now ?? DateTime.now(),
        replacedWeightKg: weightKg == this.weightKg ? replacedWeightKg : this.weightKg,
        corrections: corrections + 1,
        state: state,
        photoPath: photoPath,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'load': load.name,
        'weightKg': weightKg,
        'sets': sets,
        'reps': reps,
        'at': at.toIso8601String(),
        'recordedAt': recordedAt.toIso8601String(),
        'note': note,
        'editedAt': editedAt?.toIso8601String(),
        'replacedWeightKg': replacedWeightKg,
        'corrections': corrections,
        'state': state.name,
        'photoPath': photoPath,
      };

  static LiftEntry fromJson(Map<String, dynamic> json) => LiftEntry(
        id: json['id'] as String,
        exerciseId: (json['exerciseId'] as num).toInt(),
        exerciseName: (json['exerciseName'] as String?) ?? '',
        load: LiftLoad.values.firstWhere(
          (LiftLoad l) => l.name == json['load'],
          orElse: () => LiftLoad.stack,
        ),
        weightKg: (json['weightKg'] as num?)?.toDouble(),
        sets: (json['sets'] as num?)?.toInt() ?? 1,
        reps: (json['reps'] as num?)?.toInt() ?? 0,
        at: DateTime.parse(json['at'] as String),
        recordedAt: DateTime.parse(json['recordedAt'] as String),
        note: json['note'] as String?,
        editedAt: json['editedAt'] == null
            ? null
            : DateTime.parse(json['editedAt'] as String),
        replacedWeightKg: (json['replacedWeightKg'] as num?)?.toDouble(),
        corrections: (json['corrections'] as num?)?.toInt() ?? 0,
        state: LiftEntryState.values.firstWhere(
          (LiftEntryState v) => v.name == json['state'],
          orElse: () => LiftEntryState.local,
        ),
        photoPath: json['photoPath'] as String?,
      );
}

/// Reads a number the member typed.
///
/// A phone set to Arabic gives Arabic-Indic digits, and the decimal key can be
/// either separator. Both are accepted rather than refused: a number he typed
/// is not wrong because of the keyboard he typed it on.
String latinDigits(String raw) {
  final StringBuffer out = StringBuffer();
  for (final int unit in raw.trim().codeUnits) {
    if (unit >= 0x0660 && unit <= 0x0669) {
      out.writeCharCode(unit - 0x0660 + 0x30);
    } else if (unit >= 0x06F0 && unit <= 0x06F9) {
      out.writeCharCode(unit - 0x06F0 + 0x30);
    } else if (unit == 0x066B || unit == 0x066C) {
      out.write(unit == 0x066B ? '.' : '');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// A weight, in kilograms. Zero is not a record: a bodyweight exercise leaves
/// the field empty and records repetitions instead.
double? parseWeight(String raw) {
  final String text = latinDigits(raw).replaceAll(',', '.').trim();
  if (text.isEmpty) {
    return null;
  }
  final double? value = double.tryParse(text);
  if (value == null || value <= 0) {
    return null;
  }
  return value;
}

/// A count of sets or repetitions. Whole numbers only, one or more.
int? parseCount(String raw) {
  final String text = latinDigits(raw).trim();
  if (text.isEmpty) {
    return null;
  }
  final int? value = int.tryParse(text);
  if (value == null || value < 1) {
    return null;
  }
  return value;
}

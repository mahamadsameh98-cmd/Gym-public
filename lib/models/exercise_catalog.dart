import 'dart:convert';

import 'package:flutter/services.dart';

import 'wger_exercise.dart';

/// The ten groups the member asked for, plus cardio.
///
/// The library files an exercise under one of seven doors. The ten groups are
/// derived from the muscle the record itself names as primary, so a group is a
/// reading of the data rather than a guess; where a record names no muscle the
/// exercise falls back to its door's group, and that is the only assumption in
/// the mapping.
enum ExerciseGroup {
  chest,
  back,
  shoulders,
  biceps,
  triceps,
  legs,
  glutes,
  abs,
  forearms,
  calves,
  cardio,
}

extension ExerciseGroupText on ExerciseGroup {
  String get ar => switch (this) {
        ExerciseGroup.chest => 'الصدر',
        ExerciseGroup.back => 'الظهر',
        ExerciseGroup.shoulders => 'الكتف',
        ExerciseGroup.biceps => 'البايسبس',
        ExerciseGroup.triceps => 'الترايسبس',
        ExerciseGroup.legs => 'الرجل',
        ExerciseGroup.glutes => 'المؤخرة',
        ExerciseGroup.abs => 'البطن',
        ExerciseGroup.forearms => 'الساعد',
        ExerciseGroup.calves => 'السمانة',
        ExerciseGroup.cardio => 'كارديو',
      };

  String get key => name;
}

/// How a recorded number reads for this exercise.
///
/// The member settled this: a dumbbell is recorded per hand, a bar by the
/// plates added to it, a machine by the load on its stack, and a bodyweight
/// exercise by repetitions with an optional added weight. The label travels
/// with every record, because a number means nothing without it.
enum LiftLoad { perHand, addedPlates, stack, bodyweight }

extension LiftLoadText on LiftLoad {
  /// The line under the weight field.
  String get hint => switch (this) {
        LiftLoad.perHand => 'وزن الدمبل الواحد',
        LiftLoad.addedPlates => 'مجموع الأقراص على البار',
        LiftLoad.stack => 'الوزن اللي على الجهاز',
        LiftLoad.bodyweight => 'وزن مضاف (اختياري)',
      };

  /// What the record says when it is read back.
  String get short => switch (this) {
        LiftLoad.perHand => 'للدمبل الواحد',
        LiftLoad.addedPlates => 'أقراص',
        LiftLoad.stack => 'وزن الجهاز',
        LiftLoad.bodyweight => 'وزن مضاف',
      };
}

/// One exercise as the member sees it: the library's record, with the Arabic
/// name when we have one and the group it belongs to.
class CatalogExercise {
  const CatalogExercise({
    required this.id,
    required this.nameEn,
    required this.group,
    required this.category,
    required this.equipment,
    required this.load,
    required this.credit,
    this.nameAr,
    this.image,
    this.frames = const <String>[],
  });

  final int id;
  final String nameEn;
  final String? nameAr;
  final ExerciseGroup group;
  final String category;
  final List<String> equipment;
  final LiftLoad load;
  final ExerciseCredit credit;
  final String? image;

  /// Every frame the source drew for this movement, in order. Three for most
  /// exercises: the start, the middle and the end. The log screen plays them;
  /// a list shows the first.
  final List<String> frames;

  /// Arabic when it exists, the library's own English name when it does not.
  String get name => nameAr ?? nameEn;

  bool get hasArabicName => nameAr != null;

  static Future<List<CatalogExercise>> loadAll() async {
    final String raw =
        await rootBundle.loadString('assets/exercises/guide.json');
    final Map<String, dynamic> doc =
        jsonDecode(raw) as Map<String, dynamic>;
    return buildGuide(
      (doc['exercises'] as List<dynamic>).whereType<Map<String, dynamic>>(),
    );
  }

  /// The guide record carries its own Arabic name and its own frame, so there
  /// is no overlay to merge and no exercise without a picture.
  static List<CatalogExercise> buildGuide(
    Iterable<Map<String, dynamic>> rows,
  ) {
    final List<CatalogExercise> out = <CatalogExercise>[];
    for (final Map<String, dynamic> row in rows) {
      final List<String> equipment = _strings(row['equipment']);
      out.add(CatalogExercise(
        id: (row['id'] as num).toInt(),
        nameEn: (row['name'] as String?) ?? '',
        nameAr: (row['nameAr'] as String?)?.trim().isNotEmpty == true
            ? row['nameAr'] as String
            : null,
        group: ExerciseGroup.values.firstWhere(
          (ExerciseGroup g) => g.name == (row['group'] as String? ?? ''),
          orElse: () => ExerciseGroup.legs,
        ),
        category: (row['muscle'] as String?) ?? '',
        equipment: equipment,
        load: _load(equipment),
        image: row['image'] as String?,
        frames: (row['frames'] is List<dynamic>)
            ? (row['frames'] as List<dynamic>)
                .map((dynamic e) => '$e')
                .toList(growable: false)
            : const <String>[],
        credit: const ExerciseCredit(
          author: 'Bryl Lim',
          license: 'CC BY-SA 4.0',
          licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
          source: 'https://github.com/bryllim/workout-guide',
        ),
      ));
    }
    return out;
  }

  /// Kept separate from [loadAll] so the mapping can be tested without the asset
  /// bundle in the way.
  static List<CatalogExercise> build(
    Iterable<Map<String, dynamic>> rows,
    Map<String, dynamic> arabicNames,
  ) {
    final List<CatalogExercise> out = <CatalogExercise>[];
    for (final Map<String, dynamic> row in rows) {
      final List<String> equipment = _strings(row['equipment']);
      final int id = (row['id'] as num).toInt();
      final String? nameAr = arabicNames['$id'] as String?;
      out.add(CatalogExercise(
        id: id,
        nameEn: (row['name'] as String?) ?? '',
        nameAr: (nameAr == null || nameAr.trim().isEmpty) ? null : nameAr,
        group: _group(_strings(row['primary']), (row['door'] as String?) ?? ''),
        category: (row['category'] as String?) ?? '',
        equipment: equipment,
        load: _load(equipment),
        image: row['image'] as String?,
        credit: ExerciseCredit.fromJson(row['credit'] is Map<String, dynamic>
            ? row['credit'] as Map<String, dynamic>
            : <String, dynamic>{}),
      ));
    }
    return out;
  }

  static List<String> _strings(Object? value) => value is List<dynamic>
      ? value.map((dynamic e) => '$e').toList(growable: false)
      : const <String>[];

  /// The group the record's own primary muscle names. Order matters: the first
  /// muscle that maps wins, so a compound lift lands where its main driver is.
  static ExerciseGroup _group(List<String> primary, String door) {
    const Map<String, ExerciseGroup> byMuscle = <String, ExerciseGroup>{
      'Chest': ExerciseGroup.chest,
      'Biceps': ExerciseGroup.biceps,
      'Brachialis': ExerciseGroup.biceps,
      'Triceps': ExerciseGroup.triceps,
      'Forearms': ExerciseGroup.forearms,
      'Lats': ExerciseGroup.back,
      'Trapezius': ExerciseGroup.back,
      'Serratus anterior': ExerciseGroup.back,
      'Lower back': ExerciseGroup.back,
      'Shoulders': ExerciseGroup.shoulders,
      'Glutes': ExerciseGroup.glutes,
      'Quads': ExerciseGroup.legs,
      'Hamstrings': ExerciseGroup.legs,
      'Calves': ExerciseGroup.calves,
      'Soleus': ExerciseGroup.calves,
      'Abs': ExerciseGroup.abs,
      'Obliquus externus abdominis': ExerciseGroup.abs,
    };
    for (final String muscle in primary) {
      final ExerciseGroup? group = byMuscle[muscle];
      if (group != null) {
        return group;
      }
    }
    return switch (door) {
      'chest' => ExerciseGroup.chest,
      'back' => ExerciseGroup.back,
      'shoulders' => ExerciseGroup.shoulders,
      'arms' => ExerciseGroup.biceps,
      'legs' => ExerciseGroup.legs,
      'abs' => ExerciseGroup.abs,
      'cardio' => ExerciseGroup.cardio,
      _ => ExerciseGroup.legs,
    };
  }

  /// Which weight convention this exercise is recorded under.
  static LiftLoad _load(List<String> equipment) {
    if (equipment.isEmpty) {
      return LiftLoad.bodyweight;
    }
    if (equipment.any((String e) => e.toLowerCase().contains('bodyweight'))) {
      return LiftLoad.bodyweight;
    }
    if (equipment.any((String e) => e.toLowerCase().contains('dumbbell'))) {
      return LiftLoad.perHand;
    }
    if (equipment.any((String e) =>
        e.toLowerCase().contains('barbell') ||
        e.toLowerCase().contains('sz-bar') ||
        e.toLowerCase().contains('ez-bar'))) {
      return LiftLoad.addedPlates;
    }
    return LiftLoad.stack;
  }
}

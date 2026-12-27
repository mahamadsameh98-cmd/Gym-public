import 'dart:convert';

import 'package:flutter/services.dart';

/// One exercise from the library, with the credit that belongs to it.
///
/// The list and the drawings are Workout Guide's (CC BY-SA 4.0), and the app
/// shows neither without naming who made them. Nothing here is cropped or
/// edited: each drawing is the first frame, shown whole.
class WgerExercise {
  const WgerExercise({
    required this.id,
    required this.name,
    required this.door,
    required this.primary,
    required this.secondary,
    required this.equipment,
    required this.credit,
    this.image,
    this.imageFull,
    this.video,
  });

  final int id;
  final String name;

  /// Which of the seven doors it sits behind.
  final String door;
  final List<String> primary;
  final List<String> secondary;
  final List<String> equipment;

  /// The bundled picture, already 400x400 and never modified.
  final String? image;

  /// The full-size original, for a screen with room and a connection.
  final String? imageFull;
  final String? video;

  final ExerciseCredit credit;

  /// The library is one source now: Workout Guide (CC BY-SA 4.0 artwork by
  /// Bryl Lim, built on Everkinetic's poses). One style for every exercise, so
  /// the list does not mix photographs, renders and line drawings.
  static Future<List<WgerExercise>> load() async {
    final String raw =
        await rootBundle.loadString('assets/exercises/guide.json');
    final Map<String, dynamic> doc =
        jsonDecode(raw) as Map<String, dynamic>;
    final List<dynamic> rows = doc['exercises'] as List<dynamic>;
    return rows
        .whereType<Map<String, dynamic>>()
        .map(WgerExercise.fromGuide)
        .toList(growable: false);
  }

  /// A guide record, mapped onto the fields this screen already uses.
  /// The six doors the library screen counts by. The catalogue's finer groups
  /// (biceps, triceps, forearms, glutes, calves) sit inside them.
  static String _door(Map<String, dynamic> m) {
    final String group = (m['group'] as String?) ?? '';
    if (m['type'] == 'distance_duration') {
      return 'cardio';
    }
    return switch (group) {
      'chest' => 'chest',
      'back' => 'back',
      'shoulders' => 'shoulders',
      'biceps' || 'triceps' || 'forearms' => 'arms',
      'abs' => 'abs',
      _ => 'legs',
    };
  }

  static WgerExercise fromGuide(Map<String, dynamic> m) {
    List<String> strings(Object? v) => (v is List<dynamic>)
        ? v.map((dynamic e) => '$e').toList(growable: false)
        : const <String>[];
    return WgerExercise(
      id: (m['id'] as num).toInt(),
      name: (m['nameAr'] as String?)?.trim().isNotEmpty == true
          ? m['nameAr'] as String
          : (m['name'] as String? ?? ''),
      door: _door(m),
      primary: <String>[if (m['muscle'] is String) m['muscle'] as String],
      secondary: strings(m['secondary']),
      equipment: strings(m['equipment']),
      image: m['image'] as String?,
      credit: const ExerciseCredit(
        author: 'Bryl Lim',
        license: 'CC BY-SA 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
        source: 'https://github.com/bryllim/workout-guide',
      ),
    );
  }

  static WgerExercise fromJson(Map<String, dynamic> m) {
    List<String> strings(Object? v) => (v is List<dynamic>)
        ? v.map((dynamic e) => '$e').toList(growable: false)
        : const <String>[];
    final Object? credit = m['credit'];
    return WgerExercise(
      id: (m['id'] as num).toInt(),
      name: (m['name'] as String?) ?? '',
      door: (m['door'] as String?) ?? 'other',
      primary: strings(m['primary']),
      secondary: strings(m['secondary']),
      equipment: strings(m['equipment']),
      image: m['image'] as String?,
      imageFull: m['imageFull'] as String?,
      video: m['video'] as String?,
      credit: ExerciseCredit.fromJson(
          credit is Map<String, dynamic> ? credit : <String, dynamic>{}),
    );
  }
}

/// Who made the picture or the video, under which licence, and where it came
/// from. Shown on the item itself rather than buried in a credits page, because
/// that is what the licence asks for.
class ExerciseCredit {
  const ExerciseCredit({
    required this.author,
    required this.license,
    required this.licenseUrl,
    required this.source,
  });

  final String author;
  final String license;
  final String licenseUrl;
  final String source;

  static ExerciseCredit fromJson(Map<String, dynamic> m) => ExerciseCredit(
        author: (m['author'] as String?)?.trim().isNotEmpty == true
            ? m['author'] as String
            : 'wger',
        license: (m['license'] as String?) ?? 'CC-BY-SA 4',
        licenseUrl: (m['licenseUrl'] as String?) ?? '',
        source: (m['source'] as String?) ?? 'https://wger.de/',
      );

  /// The line under an item on a 360 screen: who made the picture and under
  /// which licence. Short on purpose, so it does not wrap into a stray word.
  String get line => 'صورة: $author · $license';

  /// The whole of it, where the licence actually lives: the detail screen. The
  /// address of the source and the fact that the picture is untouched are part
  /// of what the licence asks for, so they are said in full there.
  String get full =>
      '$line · $source · من غير تعديل';

  /// The English name of a guide record, shown small under the Arabic one.
  static const String guideNameKey = 'name';
}

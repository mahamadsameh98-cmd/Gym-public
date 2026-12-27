// The Arabic how-to guide for the moves a programmed workout uses.
//
// This is the app's own writing over the free-exercise-db names: what the move
// is, step by step, and the mistakes people make. It is a different thing from
// the browse library, which is wger's list with its own credit.

import 'dart:convert';

import 'package:flutter/services.dart';

const Map<String, String> _muscles = <String, String>{
  'chest': 'الصدر',
  'shoulders': 'الكتف',
  'triceps': 'الترايسبس',
  'quadriceps': 'أمام الفخذ',
  'glutes': 'المؤخرة',
  'hamstrings': 'خلف الفخذ',
  'lower back': 'أسفل الظهر',
  'middle back': 'منتصف الظهر',
  'lats': 'جوانب الظهر',
  'biceps': 'البايسبس',
  'forearms': 'الساعد',
  'calves': 'السمانة',
  'abdominals': 'البطن',
};
const Map<String, String> _equipment = <String, String>{
  'body only': 'وزن الجسم',
  'dumbbell': 'دمبل',
  'barbell': 'بار',
  'cable': 'كيبل',
  'machine': 'جهاز',
};

class LibraryExercise {
  const LibraryExercise(
      {required this.id,
      required this.name,
      required this.equipment,
      required this.primary,
      required this.secondary,
      required this.steps,
      required this.mistakes});

  final String id, name, equipment;
  final List<String> primary, secondary, steps, mistakes;

  static Future<List<LibraryExercise>> load() async {
    final raw = await rootBundle.loadString('assets/exercises/catalog.json');
    List<String> strings(Map<String, dynamic> e, String key) =>
        (e[key] as List<dynamic>).cast<String>();
    return (jsonDecode(raw) as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .map((e) => LibraryExercise(
            id: e['id'] as String,
            name: e['nameAr'] as String,
            equipment: e['equipment'] as String,
            primary: strings(e, 'primaryMuscles'),
            secondary: strings(e, 'secondaryMuscles'),
            steps: strings(e, 'stepsAr'),
            mistakes: strings(e, 'mistakesAr')))
        .toList(growable: false);
  }
}


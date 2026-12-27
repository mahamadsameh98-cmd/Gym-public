import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/exercise_catalog.dart';

Map<String, dynamic> _row({
  required int id,
  required String name,
  required String door,
  required List<String> primary,
  required List<String> equipment,
  String category = 'Chest',
}) =>
    <String, dynamic>{
      'id': id,
      'name': name,
      'door': door,
      'category': category,
      'primary': primary,
      'secondary': <String>[],
      'equipment': equipment,
      'image': 'images/$id.png',
      'credit': <String, dynamic>{
        'author': 'someone',
        'license': 'CC-BY-SA 4',
        'licenseUrl': 'https://example.invalid/licence',
        'source': 'https://example.invalid/exercise/$id',
      },
    };

void main() {
  test('the group comes from the muscle the record names, not from the door',
      () {
    final List<CatalogExercise> list = CatalogExercise.build(
      <Map<String, dynamic>>[
        // wger files this under "chest" but the driver it names is the shoulder.
        _row(
            id: 1,
            name: 'Overhead Press',
            door: 'chest',
            primary: <String>['Shoulders'],
            equipment: <String>['Barbell']),
        _row(
            id: 2,
            name: 'Hammer Curls',
            door: 'arms',
            primary: <String>['Biceps'],
            equipment: <String>['Dumbbell'],
            category: 'Arms'),
        _row(
            id: 3,
            name: 'Hip Thrust',
            door: 'legs',
            primary: <String>['Glutes'],
            equipment: <String>['Barbell', 'Bench'],
            category: 'Legs'),
        _row(
            id: 4,
            name: 'Standing Calf Raises',
            door: 'legs',
            primary: <String>['Calves'],
            equipment: <String>['none (bodyweight exercise)'],
            category: 'Calves'),
      ],
      <String, dynamic>{},
    );
    expect(list[0].group, ExerciseGroup.shoulders);
    expect(list[1].group, ExerciseGroup.biceps);
    expect(list[2].group, ExerciseGroup.glutes);
    expect(list[3].group, ExerciseGroup.calves);
  });

  test('a record that names no muscle falls back to its area', () {
    final List<CatalogExercise> list = CatalogExercise.build(
      <Map<String, dynamic>>[
        _row(
            id: 9,
            name: 'Wrist Curl',
            door: 'arms',
            primary: <String>[],
            equipment: <String>['Barbell'],
            category: 'Arms'),
      ],
      <String, dynamic>{},
    );
    expect(list.single.group, ExerciseGroup.biceps,
        reason: 'the door is the only thing the record gives us');
  });

  test('the weight convention follows the equipment, as he settled it', () {
    final List<CatalogExercise> list = CatalogExercise.build(
      <Map<String, dynamic>>[
        _row(
            id: 1,
            name: 'Dumbbell press',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['Dumbbell']),
        _row(
            id: 2,
            name: 'Barbell bench',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['Barbell', 'Bench']),
        _row(
            id: 3,
            name: 'Chest press machine',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['Machine']),
        _row(
            id: 4,
            name: 'Push-ups',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['none (bodyweight exercise)']),
        _row(
            id: 5,
            name: 'Cable crossover',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['Cable machine']),
      ],
      <String, dynamic>{},
    );
    expect(list[0].load, LiftLoad.perHand);
    expect(list[1].load, LiftLoad.addedPlates);
    expect(list[2].load, LiftLoad.stack);
    expect(list[3].load, LiftLoad.bodyweight);
    expect(list[4].load, LiftLoad.stack, reason: 'a cable station shows a load');
    expect(list[0].load.hint, contains('الدمبل الواحد'));
  });

  test('an Arabic name is used when we have one, and never invented', () {
    final List<CatalogExercise> list = CatalogExercise.build(
      <Map<String, dynamic>>[
        _row(
            id: 73,
            name: 'Bench Press',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['Barbell']),
        _row(
            id: 9999,
            name: 'Obscure Machine Thing',
            door: 'chest',
            primary: <String>['Chest'],
            equipment: <String>['Machine']),
      ],
      <String, dynamic>{'73': 'بنش برس بار', '9999': '   '},
    );
    expect(list[0].name, 'بنش برس بار');
    expect(list[0].hasArabicName, isTrue);
    expect(list[1].name, 'Obscure Machine Thing',
        reason: 'a blank entry is a missing name, not an empty label');
    expect(list[1].hasArabicName, isFalse);
  });

  test('the shipped library loads, in one style, with a credit on every row',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final List<CatalogExercise> list = await CatalogExercise.loadAll();
    expect(list.length, 302);
    expect(list.every((CatalogExercise e) => e.id > 0), isTrue);
    // The guide ships its own Arabic names, so no exercise is left showing an
    // English title as its name.
    expect(list.where((CatalogExercise e) => e.hasArabicName).length, 302);
    // One frame per exercise, and every one of them bundled.
    expect(list.where((CatalogExercise e) => e.image != null).length, 302);
    expect(
        list.every(
            (CatalogExercise e) => e.credit.source.contains('workout-guide')),
        isTrue,
        reason: 'every record carries the credit its licence asks for');
    expect(
        list.every((CatalogExercise e) => e.credit.license == 'CC BY-SA 4.0'),
        isTrue);
  });
}

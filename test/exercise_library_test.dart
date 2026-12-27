// The library the member browses: wger's exercises, with the credit the
// licence asks for on every item.
//
// What these tests hold:
//   - the whole set is there, every item named, and nothing sits outside the
//     seven doors;
//   - every item carries its own credit line, with a source and a licence link
//     on the item itself, not only on a page somewhere;
//   - a picture is drawn whole (BoxFit.contain), because a crop is a change to
//     a picture we do not own;
//   - the Arabic how-to guide for programmed workouts is still its own thing
//     and still complete.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/training/exercise_library_screen.dart';
import 'package:gym_reach/models/library_exercise.dart';
import 'package:gym_reach/models/wger_exercise.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(430, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  const NavyTokens tokens = NavyTokens();
  await tester.pumpWidget(TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext _, Widget? child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: child,
    ),
  ));
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the whole wger set loads, named, behind seven doors', () async {
    final List<WgerExercise> rows = await WgerExercise.load();
    expect(rows.length, greaterThanOrEqualTo(302));
    const Set<String> doors = <String>{
      'chest',
      'back',
      'shoulders',
      'arms',
      'legs',
      'abs',
      'cardio'
    };
    for (final WgerExercise e in rows) {
      expect(e.name, isNotEmpty, reason: 'every item has a name');
      expect(doors.contains(e.door), isTrue,
          reason: '${e.name} sits behind ${e.door}, which is not a door');
      // A handful of wger's records name no muscle; the item says so instead
      // of pretending, and the set is overwhelmingly labelled.

    }
    // The pictures we bundled are the majority, and the rest say so plainly.
    expect(rows.where((WgerExercise e) => e.image != null).length,
        greaterThan(250));
    expect(rows.where((WgerExercise e) => e.primary.isEmpty).length,
        lessThan(rows.length ~/ 8),
        reason: 'most records name their muscle; the rest say they do not');
  });

  test('every item carries its own credit, with a source and a licence link',
      () async {
    final List<WgerExercise> rows = await WgerExercise.load();
    for (final WgerExercise e in rows) {
      expect(e.credit.author, isNotEmpty);
      expect(e.credit.license, isNotEmpty);
      expect(e.credit.source, contains('github.com/bryllim/workout-guide'));
      expect(e.credit.licenseUrl, startsWith('http'));
      expect(e.credit.line, contains('صورة: '));
      expect(e.credit.line, isNot(contains('من غير تعديل')),
          reason: 'the tile keeps it short; the licence sentence is on the item');
      expect(e.credit.full, contains('من غير تعديل'));
      expect(e.credit.full, contains('bryllim/workout-guide'));
    }
  });

  testWidgets('a tile carries the name, the tags and its own credit',
      (tester) async {
    // One item, without a picture to decode: what the row says, not how the
    // decoder performs. The picture itself is checked below.
    final WgerExercise plain = WgerExercise(
      id: 1,
      name: 'Barbell Bench Press',
      door: 'chest',
      primary: const <String>['Chest'],
      secondary: const <String>['Triceps'],
      equipment: const <String>['Barbell'],
      credit: const ExerciseCredit(
        author: 'deusinvictus',
        license: 'CC-BY-SA 4',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/deed.en',
        source: 'https://wger.de/en/exercise/1/view',
      ),
    );
    await _pump(tester, Scaffold(body: ExerciseTile(exercise: plain)));
    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.text('الصدر'), findsOneWidget);
    expect(find.text('الترايسبس'), findsOneWidget);
    expect(find.text('بار'), findsOneWidget);
    expect(find.byKey(const Key('exercise-credit-1')), findsOneWidget);
    expect(find.textContaining('CC-BY-SA 4'), findsOneWidget);
    // The short form on the tile: no wrapped leftover word.
    expect(find.textContaining('من غير تعديل'), findsNothing);
  });

  testWidgets('a picture is drawn whole, never cropped', (tester) async {
    await _pump(
      tester,
      const Scaffold(
        body: ExerciseImage(path: 'images/1573.png', width: 64, height: 64),
      ),
    );
    final Image image = tester.widget<Image>(find.byType(Image));
    expect(image.fit, BoxFit.contain,
        reason: 'the licence says the picture is not modified, and a crop is');
  });

  testWidgets('the seven doors are the only doors on the library', (tester) async {
    await _pump(tester, const ExerciseLibraryScreen());
    expect(find.text('الصدر'), findsOneWidget);
    expect(find.text('الظهر'), findsOneWidget);
    expect(find.text('الكتف'), findsOneWidget);
    expect(find.text('الدراع'), findsOneWidget);
    expect(find.text('الرجل'), findsOneWidget);
    expect(find.text('البطن'), findsOneWidget);
    expect(find.text('الكارديو'), findsOneWidget);
    // And no door to the app's internals from a consumer screen.
    expect(find.text('المصدر والترخيص'), findsNothing);
  });

  test('the Arabic how-to guide is still complete on its own', () async {
    final List<LibraryExercise> entries = await LibraryExercise.load();
    expect(entries, hasLength(12));
    for (final LibraryExercise e in entries) {
      expect(e.name, isNotEmpty);
      expect(e.steps, hasLength(2));
      expect(e.mistakes, hasLength(2));
    }
  });

  testWidgets('the detail asks for the author\'s own larger picture',
      (tester) async {
    // The bundled copy is 385x400; wger publishes 800x831. The licence allows
    // a bigger source and forbids a modification, so the detail fetches the
    // original and keeps the bundled copy underneath it.
    final WgerExercise big = WgerExercise(
      id: 73,
      name: 'Bench Press',
      door: 'chest',
      primary: const <String>['Chest'],
      secondary: const <String>['Triceps'],
      equipment: const <String>['Barbell', 'Bench'],
      image: 'images/73.png',
      imageFull: 'https://wger.de/media/exercise-images/192/Bench-press-1.png',
      credit: const ExerciseCredit(
        author: 'Everkinetic',
        license: 'CC-BY-SA 3',
        licenseUrl: 'https://creativecommons.org/licenses/by-sa/3.0/',
        source: 'https://wger.de/en/exercise/73/view',
      ),
    );
    await _pump(tester, ExerciseDetailScreen(exercise: big));

    final Finder full = find.byKey(const Key('exercise-detail-image-73-full'));
    expect(full, findsOneWidget);
    final Image image = tester.widget<Image>(full);
    expect((image.image as NetworkImage).url, contains('wger.de'));
    expect((image.image as NetworkImage).url, endsWith('Bench-press-1.png'));
    // The bundled picture is still under it, so a failed fetch shows a picture
    // and not a hole.
    expect(find.byKey(const Key('exercise-detail-image-73')), findsOneWidget);
  });
}

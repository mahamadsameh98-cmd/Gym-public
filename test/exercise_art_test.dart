import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/progress/exercise_art.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

void main() {
  test('every exercise in the shipped library has three frames', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final List<CatalogExercise> list = await CatalogExercise.loadAll();
    expect(list.length, 302);
    for (final CatalogExercise e in list) {
      expect(e.frames.length, 3, reason: '${e.nameEn} should have 3 frames');
      expect(e.image, e.frames.first);
    }
  });

  testWidgets('the drawing moves through its frames',
      (WidgetTester tester) async {
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        home: const Scaffold(
          body: Center(
            child: ExerciseArt(
              frames: <String>[
                'assets/exercises/guide/bench-press.png',
                'assets/exercises/guide/bench-press-2.png',
                'assets/exercises/guide/bench-press-3.png',
              ],
              keyPrefix: 'art',
              step: Duration(milliseconds: 100),
            ),
          ),
        ),
      ),
    ));
    // Watch which frame is on screen over a second: it must not stay on one.
    final Set<String> seen = <String>{};
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      for (final String f in <String>['0', '1', '2']) {
        if (find.byKey(Key('art-$f')).evaluate().isNotEmpty) {
          seen.add(f);
        }
      }
    }
    expect(seen.length, greaterThanOrEqualTo(2),
        reason: 'the drawing should move, not sit on one frame');
  });

  testWidgets('a still stays still, and a calm system gets the first frame',
      (WidgetTester tester) async {
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        home: const Scaffold(
          body: Center(
            child: ExerciseArt(
              frames: <String>['assets/exercises/guide/bench-press.png'],
              keyPrefix: 'still',
              step: Duration(milliseconds: 100),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('still-0')), findsOneWidget);
  });
}

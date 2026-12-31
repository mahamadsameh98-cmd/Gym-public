// The weight chart: one window of time at a time, and one load convention per
// line. Records measured a different way are counted out loud, never drawn as
// a jump that never happened.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/features/progress/exercise_log_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/models/lift_log.dart';
import 'package:gym_reach/models/wger_exercise.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

CatalogExercise _bench() => CatalogExercise(
      id: 73,
      nameEn: 'Bench Press',
      nameAr: 'بنش برس بار',
      group: ExerciseGroup.chest,
      category: 'strength',
      equipment: const <String>['barbell'],
      load: LiftLoad.addedPlates,
      credit: ExerciseCredit.fromJson(const <String, dynamic>{}),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

Future<PrefsLiftLogStore> _seeded() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final PrefsLiftLogStore store = PrefsLiftLogStore();
  Future<void> log(LiftLoad load, double weight, int daysAgo) {
    final DateTime at = DateTime(2026, 12, 24, 12).subtract(Duration(days: daysAgo));
    return store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: load,
        weightKg: weight,
        sets: 3,
        reps: 8,
        at: at,
        now: at.add(const Duration(hours: 2)));
  }

  // Newest three on the bar, two older ones on a machine stack: the stack
  // numbers measure something else and do not belong on the same line.
  await log(LiftLoad.addedPlates, 42.5, 0);
  await log(LiftLoad.addedPlates, 40, 45);
  await log(LiftLoad.addedPlates, 35, 120);
  await log(LiftLoad.stack, 80, 200);
  await log(LiftLoad.stack, 75, 240);
  return store;
}

Widget _screen(PrefsLiftLogStore store) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ExerciseLogScreen(
          memberId: 'm1',
          exercise: _bench(),
          store: store,
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the chart draws one convention and says how many it left out',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsLiftLogStore store = await _seeded();
    await tester.pumpWidget(_screen(store));
    await _settle(tester);

    expect(find.byKey(const Key('log-chart')), findsOneWidget);
    // The line is the bar's convention, named on the card.
    expect(find.byKey(const Key('log-chart-title')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('log-chart-title'))).data,
      contains('أقراص'),
    );
    // The two machine records are counted, not plotted.
    expect(find.byKey(const Key('log-chart-skipped')), findsOneWidget);
    expect(find.textContaining('2 تسجيل'), findsOneWidget);
    expect(find.byKey(const Key('log-chart-thin')), findsNothing);
  });

  testWidgets('the range narrows the window, and a thin window says so',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsLiftLogStore store = await _seeded();
    await tester.pumpWidget(_screen(store));
    await _settle(tester);

    // The default window is the last three months: two points, so a line.
    expect(find.byKey(const Key('log-chart-thin')), findsNothing);

    // One month holds a single record: a line needs two, and the card says so
    // rather than drawing a dot as if it were a trend.
    await tester.tap(find.byKey(const Key('log-chart-range-month')));
    await _settle(tester);
    expect(find.byKey(const Key('log-chart-thin')), findsOneWidget);

    // All of it brings the oldest bar record back.
    await tester.tap(find.byKey(const Key('log-chart-range-all')));
    await _settle(tester);
    expect(find.byKey(const Key('log-chart-thin')), findsNothing);
    expect(find.byKey(const Key('log-chart-skipped')), findsOneWidget);
  });

  testWidgets('a row shows the picture of its machine', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Real file work has to happen outside the widget test's fake clock.
    late Directory tmp;
    late File photo;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('gymreach-log-photo');
      photo = File('${tmp.path}/machine.jpg');
      // A real one-pixel PNG: the row draws the file, so it has to decode.
      await photo.writeAsBytes(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));
    });
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Already gone.
      }
    });

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    final LiftEntry plain = await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 40,
        sets: 1,
        reps: 8,
        at: DateTime(2026, 12, 24, 12),
        now: DateTime(2026, 12, 24, 14));
    await store.attachPhoto('m1', plain.id, photo.path);

    await tester.pumpWidget(_screen(store));
    await _settle(tester);

    expect(find.byKey(Key('log-entry-photo-${plain.id}')), findsOneWidget);
  });
}

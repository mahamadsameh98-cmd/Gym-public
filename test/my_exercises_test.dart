import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/data/training/weight_unit.dart';
import 'package:gym_reach/features/progress/my_exercises_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/models/lift_log.dart';
import 'package:gym_reach/models/wger_exercise.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ExerciseCredit _credit = ExerciseCredit(
  author: 'someone',
  license: 'CC-BY-SA 4',
  licenseUrl: 'https://example.invalid/licence',
  source: 'https://example.invalid/exercise',
);

const List<CatalogExercise> _catalog = <CatalogExercise>[
  CatalogExercise(
    id: 73,
    nameEn: 'Bench Press',
    nameAr: 'بنش برس بار',
    group: ExerciseGroup.chest,
    category: 'Chest',
    equipment: <String>['Barbell', 'Bench'],
    load: LiftLoad.addedPlates,
    credit: _credit,
  ),
  CatalogExercise(
    id: 92,
    nameEn: 'Biceps Curls With Dumbbell',
    nameAr: 'بايسبس دمبل',
    group: ExerciseGroup.biceps,
    category: 'Arms',
    equipment: <String>['Dumbbell'],
    load: LiftLoad.perHand,
    credit: _credit,
  ),
  CatalogExercise(
    id: 194,
    nameEn: 'Dips',
    nameAr: 'ديبس',
    group: ExerciseGroup.chest,
    category: 'Chest',
    equipment: <String>['none (bodyweight exercise)'],
    load: LiftLoad.bodyweight,
    credit: _credit,
  ),
];

Widget _app(Widget child) {
  const AppTokens t = NavyTokens();
  return TokensScope(
    tokens: t,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(t),
      builder: (BuildContext context, Widget? inner) => Directionality(
        textDirection: TextDirection.rtl,
        child: inner ?? const SizedBox.shrink(),
      ),
      home: child,
    ),
  );
}

Future<void> _pump(WidgetTester tester, PrefsLiftLogStore store) async {
  await tester.pumpWidget(_app(MyExercisesScreen(
    memberId: 'm1',
    store: store,
    catalog: Future<List<CatalogExercise>>.value(_catalog),
  )));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('an empty list says what to do and the library is the door',
      (WidgetTester tester) async {
    await _pump(tester, PrefsLiftLogStore());
    expect(find.byKey(const Key('my-exercises-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('my-exercises-add')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('picker-list')), findsOneWidget);
    expect(find.byKey(const Key('picker-group-chest')), findsOneWidget);
    expect(find.byKey(const Key('picker-group-biceps')), findsOneWidget);
  });

  testWidgets('choosing an exercise puts it under its muscle group',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await _pump(tester, store);

    await tester.tap(find.byKey(const Key('my-exercises-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('picker-item-73')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('picker-added-73')), findsOneWidget);
    await tester.tap(find.byKey(const Key('picker-done')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('my-exercises-group-chest')), findsOneWidget);
    expect(find.byKey(const Key('my-exercise-73')), findsOneWidget);
    expect(find.text('لسه مفيش تسجيل'), findsOneWidget);
    expect(await store.selected('m1'), <int>{73});
  });

  testWidgets('the search narrows the library to what he typed',
      (WidgetTester tester) async {
    await _pump(tester, PrefsLiftLogStore());
    await tester.tap(find.byKey(const Key('my-exercises-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('picker-search')), 'بايسبس');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('picker-item-92')), findsOneWidget);
    expect(find.byKey(const Key('picker-item-73')), findsNothing);
  });

  testWidgets('a logged weight is kept and shown as the last one',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await _pump(tester, store);

    await tester.tap(find.byKey(const Key('my-exercise-73')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exercise-log-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('exercise-log-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('log-new-weight')), '٤٠');
    await tester.enterText(find.byKey(const Key('log-new-sets')), '3');
    await tester.enterText(find.byKey(const Key('log-new-reps')), '١٠');
    await tester.tap(find.byKey(const Key('log-new-confirm')));
    await tester.pumpAndSettle();

    final List<LiftEntry> rows = await store.entries('m1');
    expect(rows.single.weightKg, 40);
    expect(rows.single.sets, 3);
    expect(rows.single.reps, 10);
    expect(rows.single.load, LiftLoad.addedPlates);
    expect(find.byKey(const Key('log-latest')), findsOneWidget);
  });

  testWidgets('a bodyweight exercise records repetitions without a weight',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 194);
    await _pump(tester, store);

    await tester.tap(find.byKey(const Key('my-exercise-194')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exercise-log-new')));
    await tester.pumpAndSettle();
    // No weight is required here; sets and reps are.
    await tester.enterText(find.byKey(const Key('log-new-sets')), '4');
    await tester.enterText(find.byKey(const Key('log-new-reps')), '12');
    await tester.tap(find.byKey(const Key('log-new-confirm')));
    await tester.pumpAndSettle();

    final List<LiftEntry> rows = await store.entries('m1');
    expect(rows.single.weightKg, isNull);
    expect(rows.single.isBodyweightOnly, isTrue);
    expect(rows.single.reps, 12);
    expect(find.textContaining('عدّة'), findsWidgets);
  });

  testWidgets('a new weight keeps the old one and a correction marks its row',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 40,
        sets: 3,
        reps: 10,
        at: DateTime(2026, 12, 20),
        now: DateTime(2026, 12, 20, 18));
    await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 45,
        sets: 3,
        reps: 8,
        at: DateTime(2026, 12, 24),
        now: DateTime(2026, 12, 24, 18));
    await _pump(tester, store);

    await tester.tap(find.byKey(const Key('my-exercise-73')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('log-chart')), findsOneWidget,
        reason: 'two records make a line');

    final List<LiftEntry> rows = await store.entries('m1');
    final LiftEntry older = rows.last;
    // The chart card grew a row of window chips, so the older record can sit
    // below the fold on a small viewport; scroll it into view before tapping.
    await tester.ensureVisible(find.byKey(Key('log-entry-${older.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('log-entry-${older.id}')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('log-correct-weight')), '42.5');
    await tester.tap(find.byKey(const Key('log-correct-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(Key('log-entry-corrected-${older.id}')), findsOneWidget);
    final List<LiftEntry> after = await store.entries('m1');
    expect(after.length, 2, reason: 'a correction is not a new record');
    expect(after.last.weightKg, 42.5);
    expect(after.last.replacedWeightKg, 40);
    expect(after.first.weightKg, 45, reason: 'the newer record is untouched');
  });

  testWidgets('removing an exercise from the list keeps its records',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 40,
        sets: 3,
        reps: 10,
        at: DateTime(2026, 12, 20));
    await _pump(tester, store);

    await tester.tap(find.byKey(const Key('my-exercise-remove-73')));
    await tester.pumpAndSettle();
    expect(find.textContaining('هيتشال من قائمتك'), findsOneWidget);
    await tester.tap(find.byKey(const Key('exercise-remove-confirm')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('my-exercise-73')), findsNothing);
    expect(await store.selected('m1'), isEmpty);
    expect((await store.entries('m1', exerciseId: 73)).length, 1,
        reason: 'his history survives taking the exercise off the list');
  });

  testWidgets('an unreadable weight is refused with a line, not saved',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await _pump(tester, store);
    await tester.tap(find.byKey(const Key('my-exercise-73')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('exercise-log-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('log-new-weight')), 'كبير');
    await tester.enterText(find.byKey(const Key('log-new-sets')), '3');
    await tester.enterText(find.byKey(const Key('log-new-reps')), '10');
    await tester.tap(find.byKey(const Key('log-new-confirm')));
    await tester.pumpAndSettle();

    expect(find.textContaining('اكتب الوزن بالأرقام'), findsOneWidget);
    expect(await store.entries('m1'), isEmpty);
  });

  testWidgets('the unit switch rewrites the card and keeps the record in kilos',
      (WidgetTester tester) async {
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    await store.select('m1', 73);
    await store.log('m1',
        exerciseId: 73,
        exerciseName: 'بنش برس بار',
        load: LiftLoad.addedPlates,
        weightKg: 40,
        sets: 3,
        reps: 10,
        at: DateTime(2026, 12, 20));
    await _pump(tester, store);

    expect(find.textContaining('كجم'), findsWidgets);
    await tester.tap(find.byKey(const Key('my-exercises-unit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('باوند'), findsWidgets);
    expect(await WeightUnitStore().read(), WeightUnit.lb);
    final List<LiftEntry> rows = await store.entries('m1');
    expect(rows.single.weightKg, 40,
        reason: 'the unit is a way of writing the number, not a new number');
  });
}

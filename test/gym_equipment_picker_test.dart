// The member's door into machines: his own, his gym's, and a name he types
// himself. Everything he adds lands under one log id, and the same physical
// machine never becomes two rows.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_equipment_store.dart';
import 'package:gym_reach/data/member_machine_store.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/features/progress/gym_equipment_picker_screen.dart';
import 'package:gym_reach/features/progress/my_exercises_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/models/wger_exercise.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

CatalogExercise _exercise(int id, String name, ExerciseGroup group) =>
    CatalogExercise(
      id: id,
      nameEn: 'Exercise $id',
      nameAr: name,
      group: group,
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a member types his own machine and it is added under his own id',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsMemberMachineStore mine = PrefsMemberMachineStore();
    final PrefsLiftLogStore log = PrefsLiftLogStore();

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: MachinePickerScreen(
          memberId: 'm1',
          catalog: <CatalogExercise>[],
          selected: const <int>{},
          machines: mine,
          onSelect: (int logId) => log.select('m1', logId),
          pickPhoto: () async => null,
        ),
      ),
    ));
    await _settle(tester);

    expect(find.byKey(const Key('machine-picker-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('machine-picker-add-own')));
    await _settle(tester);
    await tester.enterText(
        find.byKey(const Key('machine-name')), 'الجهاز اللي عند الباب');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-section-biceps')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-load-perHand')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);

    final List<MemberMachine> rows = await mine.list('m1');
    expect(rows.length, 1);
    expect(rows.single.name, 'الجهاز اللي عند الباب');
    expect(rows.single.load, LiftLoad.perHand);
    expect(await log.selected('m1'), <int>{rows.single.logId});
  });

  testWidgets('a machine he already has is marked, not offered again',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsMemberMachineStore mine = PrefsMemberMachineStore();
    final List<MemberMachine> rows = await mine.add('m1',
        name: 'بنش مستوي', groups: <ExerciseGroup>[ExerciseGroup.chest]);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: MachinePickerScreen(
          memberId: 'm1',
          catalog: <CatalogExercise>[],
          selected: <int>{rows.single.logId},
          machines: mine,
          onSelect: (int logId) async {},
          pickPhoto: () async => null,
        ),
      ),
    ));
    await _settle(tester);

    expect(find.byKey(const Key('machine-picker-mine-label')), findsOneWidget);
    expect(find.byKey(Key('machine-picker-tracked-${rows.single.id}')),
        findsOneWidget);
    // There is no «أجهزة جيمك» list any more: the gym's board is display only.
    expect(find.byKey(const Key('machine-picker-board-label')), findsNothing);
  });

  testWidgets('«تماريني» carries his own machines by the name he gave them',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsMemberMachineStore mine = PrefsMemberMachineStore();
    final List<MemberMachine> rows = await mine.add('m1',
        name: 'جهاز البايسبس الغريب',
        groups: <ExerciseGroup>[ExerciseGroup.biceps]);
    final PrefsLiftLogStore log = PrefsLiftLogStore();
    await log.select('m1', rows.single.logId);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: MyExercisesScreen(
          memberId: 'm1',
          store: log,
          machines: mine,
          catalog: Future<List<CatalogExercise>>.value(<CatalogExercise>[]),
        ),
      ),
    ));
    await _settle(tester);

    expect(find.text('جهاز البايسبس الغريب'), findsOneWidget);
    expect(find.byKey(const Key('my-exercises-add-machine')), findsOneWidget);
  });
}

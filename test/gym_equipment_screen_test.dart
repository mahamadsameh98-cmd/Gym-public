// The gym's equipment board as its owner writes it: he types the machine's
// name himself, files it under the muscles it works, says how a number on it
// reads, and the library is a shortcut rather than a gate.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_equipment_store.dart';
import 'package:gym_reach/features/dashboards/gym_equipment_screen.dart';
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

Widget _screen(GymEquipmentStore store, List<CatalogExercise> catalog) =>
    TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: GymEquipmentScreen(
          gymId: 'g1',
          store: store,
          catalog: Future<List<CatalogExercise>>.value(catalog),
          pickPhoto: () async => null,
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a machine the owner types himself never touches the library',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await tester.pumpWidget(_screen(store, <CatalogExercise>[
      _exercise(1, 'بنش مستوي', ExerciseGroup.chest),
    ]));
    await _settle(tester);

    expect(find.byKey(const Key('equipment-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('equipment-add')));
    await _settle(tester);
    // The typed door is the first one offered.
    await tester.tap(find.byKey(const Key('equipment-add-typed')));
    await _settle(tester);

    await tester.enterText(
        find.byKey(const Key('machine-name')), 'جهاز الضهر الغريب');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-section-back')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);

    final List<GymEquipment> rows = await store.list('g1');
    expect(rows.length, 1);
    expect(rows.single.name, 'جهاز الضهر الغريب');
    expect(rows.single.exerciseId, isNull);
    expect(rows.single.groups, <ExerciseGroup>[ExerciseGroup.back]);
    expect(find.byKey(const Key('equipment-group-back')), findsOneWidget);
  });

  testWidgets('a name with no section cannot be saved',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await tester.pumpWidget(_screen(store, <CatalogExercise>[]));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('equipment-add')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('equipment-add-typed')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('machine-name')), 'جهاز');
    await _settle(tester);

    // The button answers every tap now: a disabled button that looks enabled
    // is a member pressing it and getting nothing. A tap without a section
    // saves nothing and says which part is missing.
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);
    expect(find.byKey(const Key('machine-save-why')), findsOneWidget);
    expect(await store.list('g1'), isEmpty,
        reason: 'a machine with no section is not browsable');
  });

  testWidgets('the library is still there as a shortcut',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await tester.pumpWidget(_screen(store, <CatalogExercise>[
      _exercise(371, 'ليج برس', ExerciseGroup.legs),
    ]));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('equipment-add')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('equipment-add-library')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('equipment-pick-371')));
    await _settle(tester);

    // The name and the section arrive filled from the library, and he can
    // still change either before saving.
    final TextField field =
        tester.widget<TextField>(find.byKey(const Key('machine-name')));
    expect(field.controller?.text, 'ليج برس');
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);

    final List<GymEquipment> rows = await store.list('g1');
    expect(rows.single.exerciseId, 371);
    expect(rows.single.name, 'ليج برس');
  });

  testWidgets('a machine can be renamed and removed from its own sheet',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    final List<GymEquipment> seeded = await store.add('g1',
        name: 'سكوات',
        groups: <ExerciseGroup>[ExerciseGroup.legs],
        load: LiftLoad.addedPlates,
        now: DateTime(2026, 12, 24, 12));
    final String id = seeded.single.id;

    await tester.pumpWidget(_screen(store, <CatalogExercise>[]));
    await _settle(tester);

    await tester.tap(find.byKey(Key('equipment-row-$id-legs')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('equipment-edit-sections')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('machine-name')), 'سكوات خلفي');
    await _settle(tester);
    // The gym's board is display only: there is no load convention to pick.
    expect(find.byKey(const Key('machine-load-stack')), findsNothing);
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);

    List<GymEquipment> rows = await store.list('g1');
    expect(rows.single.id, id, reason: 'a rename keeps the id');
    expect(rows.single.name, 'سكوات خلفي');

    await tester.tap(find.byKey(Key('equipment-row-$id-legs')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('equipment-remove')));
    await _settle(tester);

    rows = await store.list('g1');
    expect(rows, isEmpty);
    expect(find.byKey(const Key('equipment-empty')), findsOneWidget);
  });
}

/// Reads whether a button is disabled without depending on its widget type.
class AppButtonProbe {
  AppButtonProbe(this.tester, this.key);

  final WidgetTester tester;
  final Key key;

  bool get enabled {
    final Finder finder = find.byKey(key);
    if (finder.evaluate().isEmpty) {
      return false;
    }
    final dynamic widget = tester.widget(finder);
    try {
      return widget.onPressed != null;
    } on Object {
      return true;
    }
  }
}

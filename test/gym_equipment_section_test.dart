// The public equipment section on a gym's page: nothing when the gym has
// written nothing, and otherwise the machines by the names the owner typed,
// grouped by muscle, with a filter that narrows it to one.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_equipment_store.dart';
import 'package:gym_reach/features/gym_profile/widgets/gym_equipment_section.dart';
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

Widget _host(GymEquipmentStore store, List<CatalogExercise> catalog,
        {bool isOwner = false}) =>
    TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: Scaffold(
          body: SingleChildScrollView(
            child: GymEquipmentSection(
              gymId: 'g1',
              store: store,
              catalog: Future<List<CatalogExercise>>.value(catalog),
              isOwner: isOwner,
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a gym with no board shows no section at all',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(PrefsGymEquipmentStore(), <CatalogExercise>[
      _exercise(1, 'بنش مستوي', ExerciseGroup.chest),
    ]));
    await _settle(tester);

    expect(find.text('الأجهزة'), findsNothing);
  });

  testWidgets('machines appear under the names the owner typed',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await store.add('g1',
        name: 'بنش مستوي',
        groups: <ExerciseGroup>[ExerciseGroup.chest, ExerciseGroup.triceps],
        now: DateTime(2026, 12, 24, 12));
    await store.add('g1',
        name: 'جهاز السمانة',
        groups: <ExerciseGroup>[ExerciseGroup.calves],
        now: DateTime(2026, 12, 24, 12, 1));

    await tester.pumpWidget(_host(store, <CatalogExercise>[
      _exercise(1, 'بنش مستوي', ExerciseGroup.chest),
    ]));
    await _settle(tester);

    expect(find.text('الأجهزة'), findsOneWidget);
    expect(find.text('2 جهاز'), findsOneWidget);
    // The second machine has no library exercise and still reads by its name.
    expect(find.text('جهاز السمانة'), findsOneWidget);
    expect(find.byKey(const Key('gym-equipment-group-calves')), findsOneWidget);
    expect(find.text('بنش مستوي'), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('gym-equipment-filter-chest')));
    await _settle(tester);
    expect(find.byKey(const Key('gym-equipment-group-chest')), findsOneWidget);
    expect(find.byKey(const Key('gym-equipment-group-calves')), findsNothing);

    await tester.tap(find.byKey(const Key('gym-equipment-filter-all')));
    await _settle(tester);
    expect(find.byKey(const Key('gym-equipment-group-calves')), findsOneWidget);
  });

  testWidgets('the board is public: the switch is on, and the owner sees it too',
      (WidgetTester tester) async {
    final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
    await store.add('g1',
        name: 'بنش', groups: <ExerciseGroup>[ExerciseGroup.chest]);

    // The gym's section is the one thing that is uploaded and shown, so a
    // member sees it; the owner sees the same thing.
    expect(gymEquipmentVisibleToMembers, isTrue);

    await tester.pumpWidget(_host(store, <CatalogExercise>[], isOwner: true));
    await _settle(tester);
    expect(find.text('الأجهزة'), findsOneWidget);
  });
}

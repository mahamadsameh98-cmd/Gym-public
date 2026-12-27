// Renders the gym equipment module: the owner's board, the public section on a
// gym's page, and the subscriber's picker from his own gym.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_equipment_store.dart';
import 'package:gym_reach/data/member_machine_store.dart';
import 'package:gym_reach/features/dashboards/gym_equipment_screen.dart';
import 'package:gym_reach/features/gym_profile/widgets/gym_equipment_section.dart';
import 'package:gym_reach/features/progress/gym_equipment_picker_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

const List<int> _ids = <int>[73, 92, 194, 371, 622];

Future<void> _loadFonts() async {
  final FontLoader montserrat = FontLoader('Montserrat');
  for (final String f in <String>[
    'assets/fonts/Montserrat-Regular.ttf',
    'assets/fonts/Montserrat-SemiBold.ttf',
    'assets/fonts/Montserrat-Bold.ttf',
  ]) {
    montserrat.addFont(rootBundle.load(f));
  }
  await montserrat.load();

  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/tmp/sdk/flutter';
  final File iconFont = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(Future<ByteData>.value(
        ByteData.sublistView(iconFont.readAsBytesSync())));
    await icons.load();
  }

  final FontLoader arabic = FontLoader('Noto Sans Arabic');
  for (final String f in <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]) {
    arabic.addFont(rootBundle.load(f));
  }
  await arabic.load();
}

Future<void> _shoot(WidgetTester tester, String name,
    {double ratio = 2}) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: ratio);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  final File out = File('/downloads/shots/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(data!.buffer.asUint8List());
  // ignore: avoid_print
  print('wrote ${out.path} ${image.width}x${image.height}');
  image.dispose();
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 4; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump(const Duration(milliseconds: 120));
  }
}

Widget _wrap(Widget home, Size size) {
  const AppTokens t = NavyTokens();
  return RepaintBoundary(
    key: _shotKey,
    child: TokensScope(
      tokens: t,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(t),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: MediaQuery(
          data: MediaQueryData(size: size),
          child: home,
        ),
      ),
    ),
  );
}

Future<List<CatalogExercise>> _catalog(WidgetTester tester) async {
  final List<CatalogExercise> library =
      (await tester.runAsync(CatalogExercise.loadAll))!;
  return <CatalogExercise>[
    for (final int id in _ids)
      library.firstWhere((CatalogExercise e) => e.id == id),
  ];
}

/// A gym's board as an owner would leave it: a bench under three muscles, a
/// biceps machine, dips and a leg press.
Future<PrefsGymEquipmentStore> _seeded() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final PrefsGymEquipmentStore store = PrefsGymEquipmentStore();
  await store.add('g1',
      name: 'بنش برس بار',
      exerciseId: 73,
      groups: <ExerciseGroup>[
        ExerciseGroup.chest,
        ExerciseGroup.shoulders,
        ExerciseGroup.triceps,
      ],
      now: DateTime(2026, 12, 20, 10));
  await store.add('g1',
      name: 'بايسبس دمبل',
      exerciseId: 92,
      groups: <ExerciseGroup>[ExerciseGroup.biceps],
      now: DateTime(2026, 12, 20, 10, 1));
  await store.add('g1',
      name: 'ديبس',
      exerciseId: 194,
      groups: <ExerciseGroup>[ExerciseGroup.triceps, ExerciseGroup.chest],
      now: DateTime(2026, 12, 20, 10, 2));
  await store.add('g1',
      name: 'ليج برس',
      exerciseId: 371,
      groups: <ExerciseGroup>[ExerciseGroup.legs],
      now: DateTime(2026, 12, 20, 10, 3));
  return store;
}

/// His own machines: two he typed himself, one of them with a photo that is
/// not on this device, which is exactly what the fallback is for.
Future<PrefsMemberMachineStore> _seededMine() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final PrefsMemberMachineStore store = PrefsMemberMachineStore();
  await store.add('m1',
      name: 'الجهاز اللي جنب الباب',
      groups: <ExerciseGroup>[ExerciseGroup.biceps],
      load: LiftLoad.perHand,
      now: DateTime(2026, 12, 20, 10));
  await store.add('m1',
      name: 'بنش مايل',
      groups: <ExerciseGroup>[ExerciseGroup.chest, ExerciseGroup.shoulders],
      load: LiftLoad.addedPlates,
      now: DateTime(2026, 12, 20, 10, 1));
  await store.add('m1',
      name: 'جهاز الضهر',
      groups: <ExerciseGroup>[ExerciseGroup.back],
      load: LiftLoad.stack,
      now: DateTime(2026, 12, 20, 10, 2));
  return store;
}

void _view(WidgetTester tester, {required double width, required double ratio}) {
  tester.view.physicalSize = Size(width * ratio, width * ratio * 2000 / 900);
  tester.view.devicePixelRatio = ratio;
}

void main() {
  testWidgets('the owner board', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsGymEquipmentStore store = await _seeded();

    _view(tester, width: 540, ratio: 2);
    await tester.pumpWidget(_wrap(
      GymEquipmentScreen(
        gymId: 'g1',
        store: store,
        catalog: Future<List<CatalogExercise>>.value(catalog),
        pickPhoto: () async => null,
      ),
      const Size(540, 1200),
    ));
    await _settle(tester);
    await _shoot(tester, 'gym-equipment-owner-2x');
  });

  testWidgets('the owner board at 360', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsGymEquipmentStore store = await _seeded();

    _view(tester, width: 360, ratio: 3);
    await tester.pumpWidget(_wrap(
      GymEquipmentScreen(
        gymId: 'g1',
        store: store,
        catalog: Future<List<CatalogExercise>>.value(catalog),
        pickPhoto: () async => null,
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'gym-equipment-owner-360', ratio: 3);
  });

  testWidgets('the public section', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsGymEquipmentStore store = await _seeded();

    _view(tester, width: 540, ratio: 2);
    await tester.pumpWidget(_wrap(
      Scaffold(
        body: SingleChildScrollView(
          child: GymEquipmentSection(
            gymId: 'g1',
            store: store,
            catalog: Future<List<CatalogExercise>>.value(catalog),
          ),
        ),
      ),
      const Size(540, 1000),
    ));
    await _settle(tester);
    await _shoot(tester, 'gym-equipment-public-2x');
  });

  testWidgets('his own machines', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsMemberMachineStore mine = await _seededMine();
    final List<MemberMachine> rows = await mine.list('m1');

    _view(tester, width: 540, ratio: 2);
    await tester.pumpWidget(_wrap(
      MachinePickerScreen(
        memberId: 'm1',
        catalog: catalog,
        selected: <int>{rows.first.logId},
        machines: mine,
        onSelect: (int id) async {},
        pickPhoto: () async => null,
      ),
      const Size(540, 1000),
    ));
    await _settle(tester);
    await _shoot(tester, 'member-machines-2x');
  });

  testWidgets('his own machines at 360', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsMemberMachineStore mine = await _seededMine();
    final List<MemberMachine> rows = await mine.list('m1');

    _view(tester, width: 360, ratio: 3);
    await tester.pumpWidget(_wrap(
      MachinePickerScreen(
        memberId: 'm1',
        catalog: catalog,
        selected: <int>{rows.first.logId},
        machines: mine,
        onSelect: (int id) async {},
        pickPhoto: () async => null,
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'member-machines-360', ratio: 3);
  });
}

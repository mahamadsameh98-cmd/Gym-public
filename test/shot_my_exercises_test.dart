// Renders the training-weight module: the list, the library picker, and one
// exercise's history with its chart.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/features/progress/exercise_log_screen.dart';
import 'package:gym_reach/features/progress/exercise_picker_screen.dart';
import 'package:gym_reach/features/progress/my_exercises_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/models/lift_log.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

const List<int> _ids = <int>[73, 92, 194, 371, 622, 348];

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

/// Lets bundled images decode before the shot. `pumpAndSettle` waits forever on
/// a tree that holds an image, so the frames are pumped by hand.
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

Future<PrefsLiftLogStore> _seeded() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final PrefsLiftLogStore store = PrefsLiftLogStore();
  for (final int id in _ids) {
    await store.select('m1', id);
  }
  Future<void> log(int exerciseId, String name, LiftLoad load, double? weight,
      int sets, int reps, DateTime at) {
    return store.log('m1',
        exerciseId: exerciseId,
        exerciseName: name,
        load: load,
        weightKg: weight,
        sets: sets,
        reps: reps,
        at: at,
        now: at.add(const Duration(hours: 19)));
  }

  await log(73, 'بنش برس بار', LiftLoad.addedPlates, 35, 3, 10, DateTime(2026, 12, 10));
  await log(73, 'بنش برس بار', LiftLoad.addedPlates, 40, 3, 8, DateTime(2026, 12, 15));
  await log(73, 'بنش برس بار', LiftLoad.addedPlates, 42.5, 4, 8, DateTime(2026, 12, 22));
  await log(92, 'بايسبس دمبل', LiftLoad.perHand, 14, 3, 12, DateTime(2026, 12, 21));
  await log(194, 'ديبس', LiftLoad.bodyweight, null, 4, 12, DateTime(2026, 12, 20));
  await log(371, 'ليج برس', LiftLoad.stack, 120, 4, 10, DateTime(2026, 12, 19));
  return store;
}

void _view(WidgetTester tester, {required double width, required double ratio}) {
  tester.view.physicalSize = Size(width * ratio, width * ratio * 2000 / 900);
  tester.view.devicePixelRatio = ratio;
}

void main() {
  testWidgets('the list', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsLiftLogStore store = await _seeded();

    _view(tester, width: 540, ratio: 2);
    await tester.pumpWidget(_wrap(
      MyExercisesScreen(
        memberId: 'm1',
        store: store,
        catalog: Future<List<CatalogExercise>>.value(catalog),
      ),
      const Size(540, 1200),
    ));
    await _settle(tester);
    await _shoot(tester, 'my-exercises-2x');
  });

  testWidgets('the list at 360', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsLiftLogStore store = await _seeded();

    _view(tester, width: 360, ratio: 3);
    await tester.pumpWidget(_wrap(
      MyExercisesScreen(
        memberId: 'm1',
        store: store,
        catalog: Future<List<CatalogExercise>>.value(catalog),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'my-exercises-360', ratio: 3);
  });

  testWidgets('the library picker', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);

    _view(tester, width: 540, ratio: 2);
    await tester.pumpWidget(_wrap(
      ExercisePickerScreen(
        catalog: catalog,
        selected: <int>{73, 92},
        onSelect: (int id) async {},
      ),
      const Size(540, 1200),
    ));
    await _settle(tester);
    await _shoot(tester, 'exercise-picker-2x');
  });

  testWidgets('one exercise, with its chart', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsLiftLogStore store = await _seeded();
    final List<LiftEntry> rows = await store.entries('m1', exerciseId: 73);
    await store.correct('m1',
        entryId: rows[1].id,
        weightKg: 41,
        sets: 3,
        reps: 8,
        now: DateTime(2026, 12, 23));
    final CatalogExercise bench =
        catalog.firstWhere((CatalogExercise e) => e.id == 73);

    _view(tester, width: 540, ratio: 2);
    await tester.pumpWidget(_wrap(
      ExerciseLogScreen(memberId: 'm1', exercise: bench, store: store),
      const Size(540, 1200),
    ));
    await _settle(tester);
    await _shoot(tester, 'exercise-log-2x');
  });

  testWidgets('one exercise at 360', (WidgetTester tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.runAsync(_loadFonts);
    final List<CatalogExercise> catalog = await _catalog(tester);
    final PrefsLiftLogStore store = await _seeded();
    final CatalogExercise bench =
        catalog.firstWhere((CatalogExercise e) => e.id == 73);

    _view(tester, width: 360, ratio: 3);
    await tester.pumpWidget(_wrap(
      ExerciseLogScreen(memberId: 'm1', exercise: bench, store: store),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'exercise-log-360', ratio: 3);
  });
}

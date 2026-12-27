// Renders the two screens he complained about: the machine sheet's photo
// choice, and the exercise library's artwork at a size that reads.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/progress/exercise_picker_screen.dart';
import 'package:gym_reach/data/goals/goal_store.dart';
import 'package:gym_reach/features/progress/goal_questionnaire_screen.dart';
import 'package:gym_reach/features/progress/machine_sheet.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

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
  for (int i = 0; i < 5; i++) {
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
        home: MediaQuery(data: MediaQueryData(size: size), child: home),
      ),
    ),
  );
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the exercise library, artwork at a size that reads',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final List<CatalogExercise> library =
        (await tester.runAsync(CatalogExercise.loadAll))!;
    await tester.pumpWidget(_wrap(
      ExercisePickerScreen(
        catalog: library.take(14).toList(),
        selected: const <int>{},
        onSelect: (int _) async {},
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'exercise-library-thumbs-2x');
  });

  testWidgets('the machine sheet asks camera or gallery',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      Builder(
        builder: (BuildContext context) => Scaffold(
          backgroundColor: const NavyTokens().background,
          body: Center(
            child: AppButton(
              label: 'افتح الشيت',
              onPressed: () => showMachineSheet(
                context,
                title: 'جهاز جديد',
                name: 'بنش برس',
              ),
            ),
          ),
        ),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.tap(find.text('افتح الشيت'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-photo')));
    await _settle(tester);
    await _shoot(tester, 'machine-photo-choice-2x');
  });

  testWidgets('the goal form before saving', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      GoalQuestionnaireScreen(store: MemoryGoalStore()),
      const Size(360, 866),
    ));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('goal-weight')), '82');
    await tester.enterText(find.byKey(const Key('goal-target')), '76');
    await _settle(tester);
    await _shoot(tester, 'goal-form-2x');
  });

  testWidgets('the goal panel after saving', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      GoalQuestionnaireScreen(store: MemoryGoalStore()),
      const Size(360, 866),
    ));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('goal-weight')), '82');
    await tester.enterText(find.byKey(const Key('goal-height')), '178');
    await tester.enterText(find.byKey(const Key('goal-target')), '76');
    await tester.enterText(find.byKey(const Key('goal-age')), '27');
    await tester.tap(find.byKey(const Key('goal-sex')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('راجل').last);
    await tester.pumpAndSettle();
    // The button sits below the fold; bring it into view before tapping.
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('goal-compute')));
    await _settle(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, 240));
    await _settle(tester);
    await _shoot(tester, 'goal-panel-2x');
  });
}

// Renders the timed sessions by muscle group, and the exercise picture on the
// screen he logs a set on.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/training/exercise_tracking_screen.dart';
import 'package:gym_reach/features/training/workout_categories_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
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

  testWidgets('the timed sessions by muscle group', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    await tester.pumpWidget(_wrap(
      WorkoutCategoriesScreen(api: api),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -620));
    await _settle(tester);
    await _shoot(tester, 'timed-sessions-2x');
  });

  testWidgets('the exercise picture while logging a set',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    final Workout workout = await api.workout('timed-chest');
    await tester.pumpWidget(_wrap(
      ExerciseTrackingScreen(api: api, workout: workout),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'exercise-tracking-art-2x');
  });
}

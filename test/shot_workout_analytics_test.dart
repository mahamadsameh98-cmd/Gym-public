// Renders the workout analytics screen with a few finished sessions behind it.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/workout_analytics_screen.dart';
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

  final FontLoader icons = FontLoader('MaterialIcons');
  final File iconFont = File(
      '/home/sandbox/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    icons.addFont(
        Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())));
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

Future<void> _shoot(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary =
      tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: 2);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  final File out = File('/downloads/shots/$name.png');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(data!.buffer.asUint8List());
  // ignore: avoid_print
  print('wrote ${out.path} ${image.width}x${image.height}');
  image.dispose();
}

WorkoutResult _w(String id, DateTime at, int done) => WorkoutResult(
      id: id,
      title: 'تمرين $id',
      at: at,
      done: List<String>.generate(done, (int i) => 'تمرين $i'),
      skipped: const <String>[],
      total: 6,
      finished: true,
    );

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('workout analytics', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String me = (await api.currentMember()).id;
    final DateTime now = DateTime.now();
    await api.saveWorkoutResult(me, _w('A', now.subtract(const Duration(days: 1)), 6));
    await api.saveWorkoutResult(me, _w('B', now.subtract(const Duration(days: 4)), 5));
    await api.saveWorkoutResult(me, _w('C', now.subtract(const Duration(days: 9)), 6));
    await api.saveWorkoutResult(me, _w('D', now.subtract(const Duration(days: 16)), 4));
    await api.saveWorkoutResult(me, _w('E', now.subtract(const Duration(days: 23)), 6));
    await api.saveWorkoutResult(me, _w('F', now.subtract(const Duration(days: 30)), 3));

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(RepaintBoundary(
      key: _shotKey,
      child: TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(const NavyTokens()),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: MediaQuery(
            data: const MediaQueryData(size: Size(540, 1200)),
            child: WorkoutAnalyticsScreen(api: api, memberId: me),
          ),
        ),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    await _shoot(tester, 'workout-analytics');
  });
}

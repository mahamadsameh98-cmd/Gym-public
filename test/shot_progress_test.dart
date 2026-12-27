// Renders the member's progress page in its four states so the ring can be
// looked at instead of described.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/progress/member_progress_page.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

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
  // The face the app ships, so the render shows what the phone will show.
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
}

Future<void> _pump(WidgetTester tester, MemberProgressPage page) async {
  tester.view.physicalSize = const Size(1080, 1900);
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(RepaintBoundary(
    key: _shotKey,
    child: TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(const NavyTokens()),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG')],
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(540, 950)),
            child: page,
          ),
        ),
      ),
    ),
  ));
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('a real goal with progress', (WidgetTester tester) async {
    await _pump(
      tester,
      MemberProgressPage(
        name: 'محمد سامح',
        initial: 'م',
        metricLabel: 'كتلة الدهون',
        unit: 'كجم',
        readings: <double>[24.0, 22.6, 21.1, 19.8],
        dates: <DateTime>[DateTime(2026, 10, 1), DateTime(2026, 11, 1), DateTime(2026, 12, 1), DateTime(2026, 12, 20)],
        target: 15.0,
        higherIsBetter: false,
      ),
    );
    await _shoot(tester, 'progress-normal');
  });

  testWidgets('one reading is not a trend', (WidgetTester tester) async {
    await _pump(
      tester,
      MemberProgressPage(
        name: 'محمد سامح',
        initial: 'م',
        metricLabel: 'كتلة الدهون',
        unit: 'كجم',
        readings: <double>[24.0],
        dates: <DateTime>[DateTime(2026, 12, 20)],
        target: 15.0,
        higherIsBetter: false,
      ),
    );
    await _shoot(tester, 'progress-one-reading');
  });

  testWidgets('moved the wrong way', (WidgetTester tester) async {
    await _pump(
      tester,
      MemberProgressPage(
        name: 'محمد سامح',
        initial: 'م',
        metricLabel: 'كتلة الدهون',
        unit: 'كجم',
        // Still on the way (51 percent) but the last reading went the wrong
        // way: the ring must read 51, not 0.
        readings: <double>[24.0, 19.8, 19.4],
        dates: <DateTime>[DateTime(2026, 10, 1), DateTime(2026, 12, 1), DateTime(2026, 12, 20)],
        target: 15.0,
        higherIsBetter: false,
      ),
    );
    await _shoot(tester, 'progress-wrong-way');
  });

  testWidgets('no goal set', (WidgetTester tester) async {
    await _pump(
      tester,
      MemberProgressPage(
        name: 'محمد سامح',
        initial: 'م',
        metricLabel: 'كتلة الدهون',
        unit: 'كجم',
        readings: <double>[19.8],
        dates: <DateTime>[DateTime(2026, 12, 20)],
        target: null,
        higherIsBetter: false,
      ),
    );
    await _shoot(tester, 'progress-no-goal');
  });
}

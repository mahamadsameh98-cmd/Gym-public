// Renders the body analytics screen and the progress hub, on the current
// palette, with readings behind them.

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
import 'package:gym_reach/features/progress/body_analytics_screen.dart';
import 'package:gym_reach/features/progress/my_progress_screen.dart';
import 'package:gym_reach/models/inbody.dart';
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
  image.dispose();
}

InBodyReading _reading(String id, DateTime at, double w, double f, double m) =>
    InBodyReading(
      id: id,
      memberId: 'm-1',
      at: at,
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: w),
        InBodyField.bodyFatPercent: InBodyValue(value: f),
        InBodyField.skeletalMuscle: InBodyValue(value: m),
      },
    );

Widget _wrap(Widget home) => RepaintBoundary(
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
            data: const MediaQueryData(size: Size(540, 1300)),
            child: home,
          ),
        ),
      ),
    );

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('body analytics with three readings', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final DateTime now = DateTime.now();
    await api.saveInBodyReading(
        _reading('r1', now.subtract(const Duration(days: 75)), 88.4, 24.1, 33.2));
    await api.saveInBodyReading(
        _reading('r2', now.subtract(const Duration(days: 40)), 86.9, 22.8, 34.1));
    await api.saveInBodyReading(
        _reading('r3', now.subtract(const Duration(days: 6)), 85.2, 21.4, 35.0));

    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(_wrap(
      BodyAnalyticsScreen(api: api, memberId: 'm-1'),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    await _shoot(tester, 'body-analytics');
  });

}

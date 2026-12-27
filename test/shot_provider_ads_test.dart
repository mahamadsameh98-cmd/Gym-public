// Renders the supplements provider's ads entry and the composer it opens, so
// the card that was missing can be looked at rather than read about.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_ad_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_ads_screen.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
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

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the supplements dashboard, scrolled to the ads entry',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      ProviderDashboardScreen(
        api: MockApiClient(latency: Duration.zero),
        providerId: 'vita-sport',
      ),
      const Size(360, 800),
    ));
    await _settle(tester);

    final Finder entry = find.byKey(const Key('provider-ads-open'));
    await tester.dragUntilVisible(
      entry,
      find.byType(ListView).first,
      const Offset(0, -240),
    );
    await _settle(tester);
    // Down to the end of the page: the ads card, and whatever follows it. No
    // shipments, no stock, nothing about orders may be down here.
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await _settle(tester);
    await _shoot(tester, 'supplements-dashboard-bottom-2x');
    await _shoot(tester, 'supplements-dashboard-bottom-360', ratio: 1);
  });

  testWidgets('the composer a supplements provider writes an ad in',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      ProviderAdsScreen(
        providerId: 'vita-sport',
        enabled: true,
        surfaceNoun: 'صفحتك',
        store: GymAdStore(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'supplements-ads-composer-2x');
  });
}

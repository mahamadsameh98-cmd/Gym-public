// Renders the final five-door bar, and the account rows that took the doors
// the bar no longer has.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/account/account_screen.dart';
import 'package:gym_reach/features/subscription/subscription_screen.dart';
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

  testWidgets('the five doors, with the messages tab open',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    await api.setActiveAccount('mona@example.com', name: 'منى عبد الله');
    await tester.pumpWidget(_wrap(
      AuthScope(
        auth: MockAuthService(latency: Duration.zero),
        child: AppShell(
          api: api,
          tab: ValueNotifier<int>(3),
          onToggleTheme: () {},
        ),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    // The sponsored popup opens once per app open and covers the bar; close it
    // so the render shows the doors themselves.
    final Finder close = find.byKey(const Key('ad-popup-close'));
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close);
      await _settle(tester);
    }
    await _shoot(tester, 'tabbar-messages-2x');
  });

  testWidgets('the account rows that took the old doors',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'mona@example.com',
      password: 'Correct-Horse-9',
      name: 'منى عبد الله',
      area: 'المعادي',
      city: 'القاهرة',
    );
    await api.setActiveAccount('mona@example.com', name: 'منى عبد الله');
    await tester.pumpWidget(_wrap(
      AuthScope(
        auth: auth,
        child: AccountScreen(api: api, onToggleTheme: () {}),
      ),
      const Size(360, 900),
    ));
    await _settle(tester);
    await _shoot(tester, 'account-rows-2x');
  });
  testWidgets('the premium offer, worded without booking',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_wrap(
      SubscriptionScreen(api: api),
      const Size(360, 900),
    ));
    await _settle(tester);
    await _shoot(tester, 'premium-wording-2x');
  });
}

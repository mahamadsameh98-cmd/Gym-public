// Renders the onboarding: who he is (with the provider kinds open), where he
// is, and what he cares about.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/location/city_lookup.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/onboarding_store.dart';
import 'package:gym_reach/features/onboarding/onboarding_flow.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

/// A fix and a city name, without touching the phone or the network.
class _FakeLocation implements DeviceLocation {
  @override
  LocationProblem? get lastProblem => null;

  @override
  Future<({double lat, double lng})?> currentFix() async =>
      (lat: 30.0444, lng: 31.2357);
}

class _FakeLookup extends CityLookup {
  const _FakeLookup();

  @override
  Future<String?> cityAt(double lat, double lng,
          {required String userAgent}) async =>
      'القاهرة';
}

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

  testWidgets('who he is, with the provider kinds open',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      OnboardingRoleScreen(
        api: MockApiClient(latency: Duration.zero),
        auth: MockAuthService(),
        store: OnboardingStore(),
        location: _FakeLocation(),
        lookup: const _FakeLookup(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('role-provider-card')));
    await _settle(tester);
    await _shoot(tester, 'onboarding-role-2x');
  });

  testWidgets('where he is, with the city taken from the phone',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      OnboardingCityScreen(
        store: OnboardingStore(),
        auth: MockAuthService(),
        location: _FakeLocation(),
        lookup: const _FakeLookup(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('city-locate')));
    await _settle(tester);
    await _shoot(tester, 'onboarding-city-2x');
  });

  testWidgets('what he cares about, two chosen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      OnboardingInterestsScreen(
        store: OnboardingStore(),
        auth: MockAuthService(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('interest-gym')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('interest-coach')));
    await _settle(tester);
    await _shoot(tester, 'onboarding-interests-2x');
  });

  testWidgets('the name step, typed in', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      OnboardingUsernameScreen(
        store: OnboardingStore(),
        auth: MockAuthService(),
        location: _FakeLocation(),
        lookup: const _FakeLookup(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.enterText(
        find.byKey(const Key('username-field')), 'mohamed_sameh');
    await _settle(tester);
    await _shoot(tester, 'onboarding-username-2x');
  });

  testWidgets('the birthday step, with a date chosen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      OnboardingBirthdateScreen(
        store: OnboardingStore(),
        auth: MockAuthService(),
        location: _FakeLocation(),
        lookup: const _FakeLookup(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    Future<void> pick(Key key, String label) async {
      await tester.tap(find.byKey(key));
      await _settle(tester);
      await tester.tap(find.text(label).last);
      await _settle(tester);
    }

    // The year list opens at the youngest allowed, so 13 years back is on
    // screen; the render shows a complete date and the age under it.
    final int youngest = DateTime.now().year - 13;
    await pick(const Key('birth-day'), '5');
    await pick(const Key('birth-month'), 'أكتوبر');
    await pick(const Key('birth-year'), '$youngest');
    await _shoot(tester, 'onboarding-birthdate-2x');
  });

  testWidgets('the referral step, with a code typed in',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      OnboardingReferralScreen(
        auth: MockAuthService(latency: Duration.zero),
        store: OnboardingStore(),
      ),
      const Size(360, 800),
    ));
    await _settle(tester);
    await tester.enterText(
        find.byKey(const Key('referral-field')), 'GR-4KQ7M2XD');
    await _settle(tester);
    await _shoot(tester, 'onboarding-referral-2x');
  });
}

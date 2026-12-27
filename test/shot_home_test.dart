// Renders the home list so the gym cards can be looked at: two gyms with a
// cover, the rest on the letter fallback.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/recently_viewed_store.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

/// A mock where the first two gyms in the list have a cover, so one render
/// shows both the picture and the fallback side by side.
class _CoveredApi extends MockApiClient {
  _CoveredApi() : super(latency: Duration.zero);

  int _served = 0;

  @override
  Future<Uint8List?> providerCover(String providerId) async {
    if (_served >= 2) {
      return null;
    }
    _served++;
    final ByteData data =
        await rootBundle.load('assets/demo/coach_cover.jpg');
    return data.buffer.asUint8List();
  }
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
}

/// The gyms he opened before this visit.
final MemoryRecentlyViewedStore _recent = MemoryRecentlyViewedStore();

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the home list with covers and fallbacks',
      (WidgetTester tester) async {
    await _recent.record('iron-house');
    await _recent.record('elite-gym');
    final _CoveredApi api = _CoveredApi();
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
      name: 'عضو',
      area: 'المعادي',
      city: 'القاهرة',
    );

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;

    await tester.pumpWidget(RepaintBoundary(
      key: _shotKey,
      child: AuthScope(
        auth: auth,
        child: PaymentScope(
          payments: MockPaymentService(latency: Duration.zero),
          child: SyncScope(
            engine: MockSyncEngine(latency: Duration.zero),
            child: TokensScope(
              tokens: const NavyTokens(),
              child: PhotoScope(
                photo: ProfilePhoto(api),
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: buildAppTheme(const NavyTokens()),
                  builder: (BuildContext context, Widget? child) =>
                      Directionality(
                    textDirection: TextDirection.rtl,
                    child: child ?? const SizedBox.shrink(),
                  ),
                  home: CustomerHomeScreen(
                    api: api,
                    onOpenGym: (String _) {},
                    onOpenCoach: (String _) {},
                    onOpenAccount: () {},
                    // Two gyms he opened before, so the way-back row is in
                    // the shot.
                    recentlyViewed: _recent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));

    // A cover has to be read off the bundle and decoded before it can be
    // drawn, so the wait is real time rather than frames.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    // Down to the way-back row. Scrolled by target rather than by pixels: a
    // fixed drag lands somewhere different on every screen height.
    await tester.scrollUntilVisible(
      find.text('شوفتها قريب'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    await _shoot(tester, 'home-gyms');
  });
}

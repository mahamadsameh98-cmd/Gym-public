// Renders the home screen with a search that finds nothing, so the empty state
// can be looked at: the sentence, and the way out of it.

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

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the home screen with a search that finds nothing',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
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
                    recentlyViewed: MemoryRecentlyViewedStore(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));

    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    // A search nothing matches: the state a member reaches by mistyping.
    await tester.enterText(find.byType(TextField).first, 'zzzz');
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    final RenderRepaintBoundary boundary =
        tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final File out = File('/downloads/shots/home-empty-search-2x.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('wrote ${out.path} ${image.width}x${image.height}');
  });
}

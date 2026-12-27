// Renders the home filter sheet, with a facility picked, so the sheet can be
// looked at rather than described.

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
import 'package:gym_reach/data/recent_searches_store.dart';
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

final MemoryRecentSearchesStore _searches = MemoryRecentSearchesStore();

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the filter sheet with a facility picked',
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

    tester.view.physicalSize = const Size(1080, 2000);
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
                    recentSearches: _searches,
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

    // Fixed pumps, not pumpAndSettle: the header's drift repeats for ever, so
    // the tree never settles and a settle-based wait times out.
    // The ad popup is a modal sheet that opens with the screen: while it is
    // up its barrier sits over the header, and a tap on the filter button
    // lands on the barrier instead. Closed first, the way a member would.
    if (find.byKey(const Key('ad-popup-close')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('ad-popup-close')));
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        tester.takeException();
      }
    }
    await tester.tap(find.byKey(const Key('home-filter')));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    await tester.tap(find.text('حمام سباحة'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    await _shoot(tester, 'home-filter-sheet');
  });

  testWidgets('the searches he made before', (WidgetTester tester) async {
    await _searches.remember('جيم ٢٤');
    await _searches.remember('حديد');
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
      name: 'عضو',
      area: 'المعادي',
      city: 'القاهرة',
    );

    tester.view.physicalSize = const Size(1080, 1800);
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
                    recentSearches: _searches,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    final Finder close = find.byKey(const Key('ad-popup-close'));
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close);
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        tester.takeException();
      }
    }
    await tester.tap(find.byType(TextField).first);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    await _shoot(tester, 'home-recent-searches');
  });
}

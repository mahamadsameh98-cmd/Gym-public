// Renders the coach profile to PNG files so the result can be looked at
// instead of described. Not a gate: it asserts nothing about pixels, it only
// writes them.
//
// Three states, because the empty ones are the ones that break: a coach with
// real reviews, a coach with papers, and a coach with neither.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/coaches/coach_profile_screen.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:gym_reach/models/coach_session.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

/// A mock with three real reviews on the coach, so the star row has an average
/// to fill from.
class _RatedApi extends MockApiClient {
  _RatedApi() : super(latency: Duration.zero);

  @override
  Future<List<CoachReview>> coachReviews(String coachId) async {
    return <CoachReview>[
      CoachReview(
        id: 'r1',
        providerId: coachId,
        memberName: 'كريم',
        memberId: 'm1',
        stars: 5,
        at: DateTime(2026, 12, 18),
        note: 'متابعة دقيقة',
      ),
      CoachReview(
        id: 'r2',
        providerId: coachId,
        memberName: 'هشام',
        memberId: 'm2',
        stars: 4,
        at: DateTime(2026, 12, 12),
        note: '',
      ),
      CoachReview(
        id: 'r3',
        providerId: coachId,
        memberName: 'سيف',
        memberId: 'm3',
        stars: 5,
        at: DateTime(2026, 12, 2),
        note: '',
      ),
    ];
  }

  @override
  Future<bool> canRateProvider(String providerId) async => false;
}

/// A mock whose coach has no papers at all, so the block must not render.
class _NoPapersApi extends MockApiClient {
  _NoPapersApi() : super(latency: Duration.zero);

  @override
  Future<Coach?> coach(String coachId) async {
    return Coach(
      id: coachId,
      name: 'أحمد شعبان',
      specialty: CoachSpecialty.coach,
      headline: 'تنشيف وزيادة عضل',
      bio: 'مدرب من 2016.',
      area: 'الزمالك',
      rating: 0,
      reviews: 0,
      years: 9,
      pricePerSession: 350,
      monthlyPrice: 0,
      tags: const <String>['تنشيف', 'حديد'],
      certificates: const <String>[],
      verified: true,
      policy: CoachPolicy.standard,
      promoted: false,
      origin: ProviderOrigin.demo,
    );
  }
}

Future<void> _loadFonts() async {
  // The test renderer has no fonts of its own, so Arabic comes out as empty
  // boxes. The app's own face and an Arabic fallback are loaded here so a
  // screenshot shows the screen and not a grid of squares.
  final FontLoader montserrat = FontLoader('Montserrat');
  for (final String f in <String>[
    'assets/fonts/Montserrat-Regular.ttf',
    'assets/fonts/Montserrat-SemiBold.ttf',
    'assets/fonts/Montserrat-Bold.ttf',
  ]) {
    montserrat.addFont(rootBundle.load(f));
  }
  await montserrat.load();

  // The icon font the app ships with, from the Flutter SDK. Without it every
  // icon in a render is an empty box, which reads as a broken screen.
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

Future<void> _pump(WidgetTester tester, MockApiClient api, String coachId,
    {double height = 1500, double width = 540}) async {
  await _loadFonts();
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(RepaintBoundary(
    key: _shotKey,
    child: TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        // No debug banner: it lands in the corner of every screenshot and
        // reads as a defect on the screen being reviewed.
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(const NavyTokens()),
        locale: const Locale('ar', 'EG'),
        supportedLocales: const <Locale>[Locale('ar', 'EG')],
        // The app is Arabic first and right to left: app.dart wraps the whole
        // tree in Directionality.rtl at runtime. A shot taken without it is a
        // left-to-right layout of an Arabic screen, which is not the product.
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: MediaQueryData(size: Size(width, height)),
            child: CoachProfileScreen(api: api, coachId: coachId),
          ),
        ),
      ),
    ),
  ));
  // A bundled photograph has to be read off the asset bundle and decoded
  // before it can be drawn. A shot taken on plain pumps catches the frame
  // while the image is still null and shows an empty band where a cover
  // should be, which is a lie about the screen.
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a coach with real reviews and papers',
      (WidgetTester tester) async {
    await _pump(tester, _RatedApi(), 'c-ahmed');
    await _shoot(tester, 'coach-rated');
  });

  testWidgets('scrolled down to the posts', (WidgetTester tester) async {
    // A phone-sized window, so the shot shows what fits on a screen with the
    // subscribe bar pinned at its foot.
    await _pump(tester, _RatedApi(), 'c-ahmed', height: 900);
    // Far enough that the posts are on screen and the subscribe bar still is.
    await tester.drag(find.byType(ListView).first, const Offset(0, -1400));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    // ignore: avoid_print
    print('bar at ${tester.getTopLeft(find.byKey(const Key('coach-subscribe-bar')))}');
    // ignore: avoid_print
    print('card at ${tester.getTopLeft(find.byKey(const Key('coach-subscribe-bar')))}');
    await _shoot(tester, 'coach-scrolled');
  });

  // The same screen at 360 logical pixels: the narrowest phone the app has to
  // hold, where a row that fits at 540 either wraps or overflows.
  testWidgets('the same screen at 360', (WidgetTester tester) async {
    await _pump(tester, _RatedApi(), 'c-ahmed', width: 360);
    await _shoot(tester, 'coach-rated-s');
  });

  testWidgets('a coach with no papers', (WidgetTester tester) async {
    await _pump(tester, _NoPapersApi(), 'c-ahmed');
    await _shoot(tester, 'coach-no-papers');
  });
}

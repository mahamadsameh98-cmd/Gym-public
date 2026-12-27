// Renders the gym's reviews screen with one answered and one waiting.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_rating_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_reviews_screen.dart';
import 'package:gym_reach/models/gym_rating.dart';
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

Future<MockApiClient> _api() async {
  final MemoryGymRatingStore store = MemoryGymRatingStore();
  final DateTime now = DateTime.now();
  await store.add(GymRating(
    id: 'RT-1',
    gymId: 'iron-house',
    memberId: 'm-1',
    memberName: 'كريم فؤاد',
    stars: 5,
    note: 'الأجهزة جديدة والمدربين متابعين معايا في كل تمرين.',
    createdAt: now.subtract(const Duration(days: 9)),
    ownerReply: 'شكراً يا كابتن، مستنيينك تكمّل معانا.',
    repliedAt: now.subtract(const Duration(days: 8)),
  ));
  await store.add(GymRating(
    id: 'RT-2',
    gymId: 'iron-house',
    memberId: 'm-2',
    memberName: 'هبة عادل',
    stars: 3,
    note: 'المكان كويس بس الزحمة بعد المغرب صعبة.',
    createdAt: now.subtract(const Duration(days: 2)),
  ));
  return MockApiClient(latency: Duration.zero, gymRatingStore: store);
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('reviews', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    final MockApiClient api = await _api();
    const AppTokens t = NavyTokens();
    await tester.pumpWidget(RepaintBoundary(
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
            data: const MediaQueryData(size: Size(540, 1200)),
            child: GymReviewsScreen(api: api, gymId: 'iron-house'),
          ),
        ),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    await tester.runAsync(() => _shoot(tester, 'gym-reviews-2x'));
  });

  testWidgets('reviews at 360', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    final MockApiClient api = await _api();
    const AppTokens t = NavyTokens();
    await tester.pumpWidget(RepaintBoundary(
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
          home: GymReviewsScreen(api: api, gymId: 'iron-house'),
        ),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    await tester.runAsync(() => _shoot(tester, 'gym-reviews-360', ratio: 1));
  });
}

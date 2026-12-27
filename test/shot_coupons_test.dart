// Renders the discount code where the owner writes it and where the member
// applies it.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_coupon_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_coupons_screen.dart';
import 'package:gym_reach/features/payment/payment_screen.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/gym_coupon.dart';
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

  testWidgets('the owner writes a discount code', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await GymCouponStore().create(GymCoupon(
      id: 'cp-1',
      gymId: 'iron-house',
      code: 'WINTER',
      kind: CouponKind.fixed,
      value: 200,
      cap: 300,
      usageLimit: 50,
      usedCount: 12,
      createdAt: DateTime(2026, 12, 20),
    ));
    await GymCouponStore().create(GymCoupon(
      id: 'cp-2',
      gymId: 'iron-house',
      code: 'EID25',
      kind: CouponKind.percent,
      value: 25,
      cap: 400,
      usageLimit: 20,
      createdAt: DateTime(2026, 12, 18),
    ));

    await tester.pumpWidget(_wrap(
      const GymCouponsScreen(gymId: 'iron-house', gymName: 'أيرون هاوس'),
      const Size(360, 800),
    ));
    await _settle(tester);
    await _shoot(tester, 'gym-coupons-owner-2x');
    await _shoot(tester, 'gym-coupons-owner-360', ratio: 1);
  });

  testWidgets('the member applies a code at checkout',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('shot-coupon@example.com', name: 'عضو');
    await GymCouponStore().create(GymCoupon(
      id: 'cp-1',
      gymId: 'iron-house',
      code: 'WINTER',
      kind: CouponKind.fixed,
      value: 200,
      cap: 300,
      usageLimit: 50,
      createdAt: DateTime(2026, 12, 20),
    ));
    final BookingDraft draft = BookingDraft(
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      branchId: 'iron-zamalek',
      branchName: 'فرع الزمالك',
      planId: 'm',
      planName: 'شهري',
      planPeriod: '30 يوم',
      startDate: DateTime(2026, 12, 25),
      endsAt: DateTime(2027, 1, 24),
      amount: 1000,
    );

    await tester.pumpWidget(
        _wrap(PaymentScreen(api: api, draft: draft), const Size(360, 900)));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('coupon-input')), 'winter');
    await tester.tap(find.byKey(const Key('coupon-apply')));
    await _settle(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -260));
    await _settle(tester);
    await _shoot(tester, 'member-coupon-checkout-2x');
    await _shoot(tester, 'member-coupon-checkout-360', ratio: 1);
  });

  testWidgets('the owner form in a fixed amount', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrap(
      const GymCouponsScreen(gymId: 'iron-house', gymName: 'أيرون هاوس'),
      const Size(360, 800),
    ));
    await _settle(tester);
    // Switch to a fixed amount: the value field must say so, and nothing may
    // still ask for a percentage.
    await tester.tap(find.byKey(const Key('coupon-kind-fixed')));
    await _settle(tester);
    await _shoot(tester, 'gym-coupons-fixed-2x');
  });
}

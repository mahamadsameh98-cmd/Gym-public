// A gym's discount code: four fields, one gym, a cap and a use limit.

import 'package:flutter/material.dart';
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

GymCoupon _coupon({
  String gymId = 'iron-house',
  String code = 'SUMMER',
  CouponKind kind = CouponKind.percent,
  int value = 20,
  int cap = 300,
  int limit = 50,
  int used = 0,
}) =>
    GymCoupon(
      id: 'cp-$code-$used',
      gymId: gymId,
      code: code,
      kind: kind,
      value: value,
      cap: cap,
      usageLimit: limit,
      usedCount: used,
      createdAt: DateTime(2026, 12, 20),
    );

Widget _wrap(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
    });
    await tester.pump(const Duration(milliseconds: 40));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a percentage is capped, and a fixed amount reads as a percentage',
      () {
    // 20% of 2000 is 400, but the cap is 300.
    expect(_coupon().discountFor(2000), 300);
    // A fixed 200 off a 1000 plan is the same saving as 20%.
    final GymCoupon fixed =
        _coupon(kind: CouponKind.fixed, value: 200, cap: 500);
    expect(fixed.discountFor(1000), 200);
    expect(fixed.percentFor(1000), 20);
    // 199 off 1000 reads as 19%, never as 20%.
    expect(_coupon(kind: CouponKind.fixed, value: 199, cap: 500).percentFor(1000),
        19);
    // A code bigger than the plan makes the plan free, not negative.
    expect(_coupon(kind: CouponKind.fixed, value: 5000, cap: 5000).discountFor(300),
        300);
  });

  test('a spent code takes nothing off', () {
    expect(_coupon(limit: 2, used: 2).discountFor(2000), 0);
    expect(_coupon(limit: 2, used: 2).isSpent, isTrue);
  });

  test('a code belongs to one gym, and its uses run out', () async {
    final GymCouponStore store = GymCouponStore();
    await store.create(_coupon(limit: 1));
    // A different gym does not see it.
    expect(await store.find('vita-sport', 'SUMMER'), isNull);
    // The same gym does, and case does not matter.
    expect((await store.find('iron-house', 'summer'))?.code, 'SUMMER');
    // One use is all it has.
    expect(await store.consume('iron-house', 'cp-SUMMER-0'), isNotNull);
    expect(await store.consume('iron-house', 'cp-SUMMER-0'), isNull);
    expect((await store.find('iron-house', 'SUMMER'))!.isSpent, isTrue);
  });

  test('a code cannot be written twice for one gym', () async {
    final GymCouponStore store = GymCouponStore();
    await store.create(_coupon());
    expect(() => store.create(_coupon(code: 'summer')), throwsStateError);
  });

  testWidgets('the member applies a code and the total drops',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('fresh3@example.com', name: 'عضو جديد');
    await GymCouponStore().create(_coupon());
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
      amount: 2000,
    );
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(PaymentScreen(api: api, draft: draft)));
    await _settle(tester);

    await tester.enterText(find.byKey(const Key('coupon-input')), 'summer');
    await tester.tap(find.byKey(const Key('coupon-apply')));
    await _settle(tester);

    // 20% of 2,000 is 400, capped at 300, so the member owes 1,700.
    expect(find.text('خصم SUMMER'), findsOneWidget);
    expect(find.text('- 300 ج.م'), findsOneWidget);
    expect(find.text('1,700 ج.م'), findsWidgets);
    expect(find.textContaining('الخصم 15%'), findsOneWidget);
  });

  testWidgets('a code for another gym is refused by name',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('fresh4@example.com', name: 'عضو جديد');
    await GymCouponStore().create(_coupon(gymId: 'vita-sport'));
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
      amount: 2000,
    );
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(PaymentScreen(api: api, draft: draft)));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('coupon-input')), 'SUMMER');
    await tester.tap(find.byKey(const Key('coupon-apply')));
    await _settle(tester);

    expect(find.text('الكود ده مش متسجل للجيم ده.'), findsOneWidget);
    expect(find.text('2,000 ج.م'), findsWidgets);
  });

  testWidgets('the owner writes a code with the four fields',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(
      const GymCouponsScreen(gymId: 'iron-house', gymName: 'أيرون هاوس'),
    ));
    await _settle(tester);
    expect(find.byKey(const Key('coupon-empty')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('coupon-code')), 'EID25');
    await tester.enterText(find.byKey(const Key('coupon-value')), '25');
    await tester.enterText(find.byKey(const Key('coupon-cap')), '200');
    await tester.enterText(find.byKey(const Key('coupon-limit')), '40');
    await tester.tap(find.byKey(const Key('coupon-create')));
    await _settle(tester);

    expect(find.byKey(const Key('coupon-row-EID25')), findsOneWidget);
    expect(find.textContaining('اتستخدم 0 من 40'), findsOneWidget);
    // The code is this gym's, so the member's checkout finds it.
    final GymCoupon? stored = await GymCouponStore().find('iron-house', 'EID25');
    expect(stored, isNotNull);
    expect(stored!.value, 25);
    expect(stored.cap, 200);
    expect(stored.usageLimit, 40);
  });
}

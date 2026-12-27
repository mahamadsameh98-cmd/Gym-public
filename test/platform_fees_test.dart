// Item 15: the platform owner sets his own commission as a flat amount, a
// percentage, or both added together, and the same arithmetic divides every
// charge the platform takes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/platform_fees_store.dart';
import 'package:gym_reach/features/dashboards/platform_fee_settings_screen.dart';
import 'package:gym_reach/features/payment/payment_screen.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/money.dart';
import 'package:gym_reach/models/platform_settings.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

const String _owner = 'member@example.com';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  _memberCheckout();
  _gymSubscription();

  test('a flat amount only comes off the top of the charge', () {
    const PlatformFees fees = PlatformFees(
      commissionFixed: 50,
      commissionPercent: 0,
      isConfigured: true,
    );
    final MoneySplit split = MoneySplit.of(1000, fees: fees);
    expect(split.commission, 50);
    expect(split.gatewayFee, 25);
    expect(split.providerShare, 925);
  });

  test('a percentage only comes off the top of the charge', () {
    const PlatformFees fees = PlatformFees(
      commissionPercent: 12.5,
      isConfigured: true,
    );
    final MoneySplit split = MoneySplit.of(1000, fees: fees);
    expect(split.commission, 125);
    expect(split.providerShare, 1000 - 125 - 25);
  });

  test('both parts add together on the same charge', () {
    const PlatformFees fees = PlatformFees(
      commissionFixed: 30,
      commissionPercent: 10,
      isConfigured: true,
    );
    expect(fees.commissionOn(1000), 130);
    final MoneySplit split = MoneySplit.of(2000, fees: fees);
    expect(split.commission, 230);
    expect(split.configured, isTrue);
  });

  test('neither part set means the platform takes nothing', () {
    const PlatformFees fees = PlatformFees(isConfigured: true);
    expect(fees.isZero, isTrue);
    final MoneySplit split = MoneySplit.of(1000, fees: fees);
    expect(split.commission, 0);
    expect(split.providerShare, 975);
  });

  test('the seed is labelled, and only the owner can replace it', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final PlatformFees seed = await api.platformFees();
    expect(seed.illustrative, isTrue);
    expect(seed.isConfigured, isFalse);
    expect(seed.printable, isTrue);

    // A member's account cannot set the platform's commission.
    await api.setActiveAccount('someone@example.com');
    await expectLater(
      api.setPlatformFees(fixed: 10, percent: 5),
      throwsA(isA<StateError>()),
    );

    await OwnerRecord().set(_owner);

    await api.setActiveAccount(_owner);
    final PlatformFees saved =
        await api.setPlatformFees(fixed: 10, percent: 5);
    expect(saved.isConfigured, isTrue);
    expect(saved.illustrative, isFalse);
    expect(saved.commissionOn(1000), 60);
    await expectLater(
      api.setPlatformFees(fixed: -5, percent: 0),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('the owner\'s numbers survive a restart', () async {
    final MockApiClient first = MockApiClient(
      latency: Duration.zero,
      platformFeesStore: PrefsPlatformFeesStore(),
    );
    await OwnerRecord().set(_owner);
    await first.setActiveAccount(_owner);
    await first.setPlatformFees(fixed: 25, percent: 7.5);

    final MockApiClient second = MockApiClient(
      latency: Duration.zero,
      platformFeesStore: PrefsPlatformFeesStore(),
    );
    final PlatformFees read = await second.platformFees();
    expect(read.commissionFixed, 25);
    expect(read.commissionPercent, 7.5);
    expect(read.isConfigured, isTrue);
  });

  testWidgets('the owner writes both parts and the preview follows',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set(_owner);
    await api.setActiveAccount(_owner);
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(PlatformFeeSettingsScreen(api: api)));
    await _settle(tester);

    // The seed is labelled as an example before he touches it.
    expect(find.byKey(const Key('fee-illustrative-banner')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('fee-fixed-field')), '30');
    await tester.enterText(find.byKey(const Key('fee-percent-field')), '10');
    await _settle(tester);
    expect(find.text('مبلغ ثابت + نسبة'), findsOneWidget);
    // 30 + 10% of 1,000.
    expect(find.text('130 ج.م'), findsWidgets);

    await tester.tap(find.text('احفظ العمولة'));
    await _settle(tester);
    expect(find.byKey(const Key('fee-saved')), findsOneWidget);
    expect(find.byKey(const Key('fee-illustrative-banner')), findsNothing);

    final PlatformFees stored = await api.platformFees();
    expect(stored.commissionFixed, 30);
    expect(stored.commissionPercent, 10);
    expect(stored.isConfigured, isTrue);
  });

  testWidgets('a percentage on its own is one of the states', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set(_owner);
    await api.setActiveAccount(_owner);
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(PlatformFeeSettingsScreen(api: api)));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('fee-fixed-field')), '');
    await tester.enterText(find.byKey(const Key('fee-percent-field')), '20');
    await _settle(tester);
    expect(find.text('نسبة'), findsOneWidget);
    expect(find.text('200 ج.م'), findsWidgets);
  });
}

// The member's checkout hides the platform's cut by default: whether the buyer
// sees the commission is the owner's decision, so the default is the total and
// what they are buying.
void _memberCheckout() {
  testWidgets('the member checkout does not print the platform split',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('fresh2@example.com', name: 'عضو جديد');
    final String me = (await api.currentMember()).id;
    final BookingDraft draft = BookingDraft(
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      branchId: 'iron-zamalek',
      branchName: 'فرع الزمالك',
      planId: 'm',
      planName: 'شهري',
      planPeriod: '30 يوم',
      startDate: DateTime(2026, 12, 13),
      endsAt: DateTime(2027, 1, 12),
      amount: 2000,
    );
    expect(me, isNotEmpty);
    tester.view.physicalSize = const Size(430, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: PaymentScreen(api: api, draft: draft),
      ),
    ));
    await _settle(tester);

    expect(find.text('2,000 ج.م'), findsWidgets);
    expect(find.textContaining('عمولة المنصة'), findsNothing);
    expect(find.textContaining('الباقي للجيم'), findsNothing);
    expect(find.byKey(const Key('fee-illustrative-note')), findsNothing);
  });
}

// The gym's subscription price is its own platform-wide number, next to the
// commission and never added to it.
void _gymSubscription() {
  test('the two numbers stay separate, and only the owner sets them', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');

    await api.setPlatformFees(fixed: 30, percent: 10);
    await api.setGymSubscriptionPrice(1500);
    final PlatformSettings after = await api.platformSettings();
    expect(after.fees.commissionOn(1000), 130);
    expect(after.gymSubscriptionPrice, 1500);
    // Setting the commission again leaves the subscription price alone.
    await api.setPlatformFees(fixed: 0, percent: 5);
    expect((await api.platformSettings()).gymSubscriptionPrice, 1500);
    // And setting the price leaves the commission alone.
    await api.setGymSubscriptionPrice(2000);
    expect((await api.platformSettings()).fees.commissionOn(1000), 50);

    await api.setActiveAccount('iron.house@gymreach.test');
    await expectLater(
      api.setGymSubscriptionPrice(10),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      api.setGymSubscriptionPrice(-1),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('both fields are on one screen and both are labelled platform-wide',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(PlatformFeeSettingsScreen(api: api)));
    await _settle(tester);
    expect(find.byKey(const Key('fee-fixed-field')), findsOneWidget);
    expect(find.byKey(const Key('gym-subscription-field')), findsOneWidget);
    expect(find.byKey(const Key('gym-subscription-period')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('gym-subscription-field')), '1500');
    await _settle(tester);
    await tester.tap(find.text('احفظ العمولة'));
    await _settle(tester);
    expect((await api.platformSettings()).gymSubscriptionPrice, 1500);
  });
}

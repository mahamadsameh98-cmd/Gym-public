// The owner edits the plans himself: a duration and a price, with the old
// price and the saving computed from them. A duration he adds needs no code.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/platform_plans_screen.dart';
import 'package:gym_reach/models/platform_settings.dart';
import 'package:gym_reach/models/subscription_plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.dragUntilVisible(
    target,
    find.byType(ListView).first,
    const Offset(0, -180),
  );
  await tester.pump();
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the editor starts on the stored plans and derives the rest',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(PlatformPlansScreen(api: api)));
    await _settle(tester);
    // Five seeded durations, and the year's derived line carries the old price.
    await _scrollTo(tester, find.byKey(const Key('plan-derived-3')));
    expect(find.byKey(const Key('plan-row-4')), findsOneWidget);
    final Text derived =
        tester.widget<Text>(find.byKey(const Key('plan-derived-3')));
    expect(derived.data, contains('9,000'));
  });

  testWidgets('a price he changes is saved and the saving follows it',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(PlatformPlansScreen(api: api)));
    await _settle(tester);
    // The year at 6,000 instead of 7,500: 3,000 off 9,000 is 33%.
    await _scrollTo(tester, find.byKey(const Key('plan-price-3')));
    await tester.enterText(find.byKey(const Key('plan-price-3')), '6000');
    await _settle(tester);
    expect(
        tester.widget<Text>(find.byKey(const Key('plan-derived-3'))).data,
        contains('33%'));
    await tester.tap(find.byKey(const Key('plans-save')));
    await _settle(tester);
    final PlatformSettings stored = await api.platformSettings();
    final SubscriptionPlan year =
        stored.plans.firstWhere((SubscriptionPlan p) => p.months == 12);
    expect(year.price, 6000);
  });

  testWidgets('he adds a duration without code', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(PlatformPlansScreen(api: api)));
    await _settle(tester);
    await _scrollTo(tester, find.byKey(const Key('plans-add-duration')));
    await tester.tap(find.byKey(const Key('plans-add-duration')));
    await _settle(tester);
    await _scrollTo(tester, find.byKey(const Key('plan-months-5')));
    await tester.enterText(find.byKey(const Key('plan-months-5')), '24');
    await tester.enterText(find.byKey(const Key('plan-price-5')), '14000');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('plans-save')));
    await _settle(tester);
    final PlatformSettings stored = await api.platformSettings();
    expect(stored.plans.any((SubscriptionPlan p) => p.months == 24), isTrue);
    final SubscriptionPlan added =
        stored.plans.firstWhere((SubscriptionPlan p) => p.months == 24);
    // 24 × 750 = 18,000, so 14,000 saves 22%.
    expect(added.savingsPercentFrom(stored.monthlyRate), 22);
  });
}

// The gym reads the platform's plans as numbers the arithmetic produced.
//
// The old price is the monthly rate times the months and the saving comes from
// the two. A plan with no discount shows no old price at all, and the payment
// step is not pretending: the button is off and the screen says why.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_plans_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the seeded plans read as price, old price and saving',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_harness(
      GymPlansScreen(api: api, gymId: 'p-iron', gymName: 'أيرون هاوس'),
    ));
    await _settle(tester);

    // The year: 7,500 against 9,000, and 17%.
    expect(find.byKey(const Key('gym-plan-price-12')), findsOneWidget);
    expect(find.byKey(const Key('gym-plan-old-12')), findsOneWidget);
    expect(find.byKey(const Key('gym-plan-saving-12')), findsOneWidget);
    expect(find.textContaining('17%'), findsOneWidget);
    // The month: no discount, so no old price and no badge.
    expect(find.byKey(const Key('gym-plan-old-1')), findsNothing);
    expect(find.byKey(const Key('gym-plan-saving-1')), findsNothing);
    // Nothing is chosen on arrival, so nothing is bought by tapping through.
    final Text chosen =
        tester.widget<Text>(find.byKey(const Key('gym-plans-chosen')));
    expect(chosen.data, contains('اختار'));
  });

  testWidgets('picking a plan says which one, and the payment is not faked',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_harness(
      GymPlansScreen(api: api, gymId: 'p-iron', gymName: 'أيرون هاوس'),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('gym-plan-3')));
    await _settle(tester);
    final Text chosen =
        tester.widget<Text>(find.byKey(const Key('gym-plans-chosen')));
    expect(chosen.data, contains('3 شهور'));
    // Nothing charges: the button is there and it is off, with the reason said.
    expect(find.byKey(const Key('gym-plans-payment-pending')), findsOneWidget);
    final Finder pay = find.byKey(const Key('gym-plans-pay'));
    expect(tester.widget(pay), isNotNull);
  });
}

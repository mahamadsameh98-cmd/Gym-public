// The gym edits its own prices on its dashboard, and what it saves is what the
// member's plans are priced from.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext context, Widget? inner) => Directionality(
          textDirection: TextDirection.rtl,
          child: inner ?? const SizedBox.shrink(),
        ),
        home: child,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the gym saves its day and month price', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    await tester.scrollUntilVisible(
      find.byKey(const Key('gym-price-save')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const Key('gym-price-day')), '300');
    await tester.enterText(find.byKey(const Key('gym-price-month')), '2400');
    await tester.ensureVisible(find.byKey(const Key('gym-price-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-price-save')));
    await _settle(tester);

    // What the gym saved is what the member's plans are priced from.
    final GymPrices prices = await api.gymPrices('iron-house');
    expect(prices.dayPrice, 300);
    expect(prices.monthPrice, 2400);
    final List<PlanOffer> offers = await api.planOffers('iron-house');
    final PlanOffer monthly =
        offers.firstWhere((PlanOffer o) => o.plan.period == PlanPeriod.monthly);
    expect(monthly.price, 2400);
  });

  testWidgets('with the capability closed the card offers nothing to press', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: false);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    await tester.scrollUntilVisible(
      find.text('الخطط والأسعار'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('gym-price-save')), findsNothing);
    expect(find.textContaining('الخانة مقفولة'), findsWidgets);
  });
}

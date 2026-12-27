import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget home) {
  const AppTokens t = NavyTokens();
  return TokensScope(
    tokens: t,
    child: MaterialApp(theme: buildAppTheme(t), home: home),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a cheaper day plan is priced per day, never per month',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<PlanOffer> offers = await api.planOffers('fit-zone');
    // The defect this guards: the page printed the cheapest number beside
    // «/ الشهر» whatever plan it came from.
    final PlanOffer cheapest = offers.reduce(
      (PlanOffer a, PlanOffer b) => a.price <= b.price ? a : b,
    );
    expect(cheapest.plan.period, PlanPeriod.daily,
        reason: 'the demo gym is the case that was wrong');

    await tester.pumpWidget(
      _host(GymProfileScreen(api: api, gymId: 'fit-zone')),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    // The price lives at the foot of the page, and the bar over it only shows
    // while that card is off screen. Scroll to the card.
    await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
    await _settle(tester);

    expect(find.textContaining('/ الشهر'), findsNothing);
    expect(
      find.textContaining('${cheapest.price} ج.م / اليوم'),
      findsWidgets,
      reason: 'the day plan says it is a day price',
    );
  });
}

// No screen prints a price of its own: every number a member reads comes from
// the gym or the specialist it belongs to.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/features/nutrition/nutrition_follow_up_screen.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  testWidgets('the gym page footer reads the lowest of the gym\'s own plans', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await api.setGymPrices(
        gymId: 'iron-house', dayPrice: 300, monthPrice: 2400);

    await tester
        .pumpWidget(_app(GymProfileScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);

    expect(find.textContaining('من 300'), findsOneWidget);
    expect(find.textContaining('من 250'), findsNothing);
  });

  testWidgets('a specialist with no offer shows no price at all', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(NutritionFollowUpScreen(api: api)));
    await _settle(tester);

    expect(find.textContaining('/ الشهر'), findsNothing);
    expect(find.textContaining('250'), findsNothing);
  });

  testWidgets('the price shown is the one the specialist set', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-sara', grant: 'prices', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-sara', grant: 'offers', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-sara', grant: 'duration', enabled: true);
    await api.createProviderOffer(
      providerId: 'n-sara',
      title: 'متابعة شهر',
      subtitle: 'خطة أسبوعية وقياسات',
      priceBefore: 400,
      priceAfter: 350,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );

    await tester.pumpWidget(_app(NutritionFollowUpScreen(api: api)));
    await _settle(tester);

    expect(find.textContaining('350'), findsOneWidget);
    expect(find.textContaining('250'), findsNothing);
  });
}

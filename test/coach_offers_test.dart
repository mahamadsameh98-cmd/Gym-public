// A coach's and a nutrition specialist's dashboard carry the same offers the
// gym has: the owner's switch decides whether the composer is there at all.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('a coach with the offers switch on writes an offer',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-ahmed', grant: 'offers', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-ahmed', grant: 'prices', enabled: true);
    tester.view.physicalSize = const Size(430, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
        _app(ProviderDashboardScreen(api: api, providerId: 'c-ahmed')));
    await _settle(tester);

    expect(find.byKey(const Key('gym-offer-compose')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('gym-offer-compose')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-offer-compose')));
    await _settle(tester);
    expect(find.text('عرض جديد'), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('gym-offer-title')), '8 حصص بسعر أقل');
    await tester.enterText(
        find.byKey(const Key('gym-offer-price-before')), '800');
    await tester.enterText(
        find.byKey(const Key('gym-offer-price-after')), '600');
    await tester.ensureVisible(find.byKey(const Key('gym-offer-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-offer-save')));
    await _settle(tester);

    final GymOffer saved = (await api.providerOffers('c-ahmed')).single;
    expect(saved.title, '8 حصص بسعر أقل');
    expect(saved.priceAfter, 600);
    expect(find.text('600 ج.م'), findsOneWidget);
  });

  testWidgets('a nutrition specialist with the switch closed gets no composer',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
        _app(ProviderDashboardScreen(api: api, providerId: 'n-sara')));
    await _settle(tester);

    expect(find.byKey(const Key('gym-offer-compose')), findsNothing);
    expect(find.textContaining('الخانة مقفولة دلوقتي'), findsOneWidget);
  });
}

// The gym's offers screen: it writes its own offer while the owner's switch is
// on, and offers nothing to press while the switch is off.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_offer_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

// TokensScope above MaterialApp, as in the app: a sheet is its own route and
// would not see a scope placed inside the home widget.
Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('with the switch on, the gym writes an offer and sees it listed',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    expect(find.byKey(const Key('gym-offer-compose')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('gym-offer-compose')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-offer-compose')));
    await _settle(tester);
    expect(find.text('عرض جديد'), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('gym-offer-title')), 'أسبوع مجاني للطرفين');
    await tester.enterText(
        find.byKey(const Key('gym-offer-terms')), 'اعزم صاحبك واتدربوا أسبوع.');
    await tester.ensureVisible(find.byKey(const Key('gym-offer-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-offer-save')));
    await _settle(tester);

    expect(find.text('أسبوع مجاني للطرفين'), findsOneWidget);
    expect((await api.gymOffers('iron-house')).single.subtitle,
        'اعزم صاحبك واتدربوا أسبوع.');
  });

  testWidgets('with the switch off, nothing to press and it says why',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
      providerId: 'p-iron',
      grant: 'offers',
      enabled: false,
    );
    tester.view.physicalSize = const Size(430, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    expect(find.byKey(const Key('gym-offer-compose')), findsNothing);
    // The offers card is the one that names the offers switch, so this stays
    // specific now that another capability card sits above it.
    expect(find.textContaining('خانة العروض للجيم'), findsOneWidget);
    expect(find.textContaining('الخانة مقفولة دلوقتي'), findsWidgets);
  });

  testWidgets('an offer with prices and a duration shows both, and counts down',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'duration', enabled: true);
    tester.view.physicalSize = const Size(430, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    await tester.ensureVisible(find.byKey(const Key('gym-offer-compose')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-offer-compose')));
    await _settle(tester);

    await tester.enterText(
        find.byKey(const Key('gym-offer-title')), 'أسبوع بسعر أقل');
    await tester.enterText(
        find.byKey(const Key('gym-offer-price-before')), '2000');
    await tester.enterText(
        find.byKey(const Key('gym-offer-price-after')), '1500');
    await tester.enterText(find.byKey(const Key('gym-offer-duration')), '7');
    await tester.ensureVisible(find.byKey(const Key('gym-offer-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-offer-save')));
    await _settle(tester);

    // The tile prints prices through the shared formatter, so they carry the
    // thousands separator every other price in the app does.
    expect(find.text('1,500 ج.م'), findsOneWidget);
    expect(find.text('2,000'), findsOneWidget);
    // Seven days from the moment it was written, so the clock reads six days
    // and change; what matters is that a countdown is on the tile at all.
    expect(find.textContaining('فاضل'), findsOneWidget);
    expect((await api.gymOffers('iron-house')).single.durationValue, 7);
  });

  testWidgets('a finished offer stays in the list, faded and marked',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await GymOfferStore().add(GymOffer(
      id: 'go-old',
      gymId: 'iron-house',
      title: 'عرض خلص',
      subtitle: '',
      createdAt: DateTime.now().subtract(const Duration(days: 3)),
      durationValue: 1,
    ));
    tester.view.physicalSize = const Size(430, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    expect(find.text('عرض خلص'), findsOneWidget);
    expect(find.text('خلص'), findsOneWidget);
    // Still removable, because the provider decides when it goes.
    expect(find.byKey(const Key('gym-offer-remove-go-old')), findsOneWidget);
    final Opacity faded = tester.widget<Opacity>(find
        .ancestor(of: find.text('عرض خلص'), matching: find.byType(Opacity))
        .first);
    expect(faded.opacity, lessThan(1));
  });
}

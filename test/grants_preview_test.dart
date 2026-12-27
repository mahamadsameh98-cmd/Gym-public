// The owner's glance: what each provider type has been given, and what changes
// when he flips a switch.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/admin_dashboard_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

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
  test('the shared capabilities are offered to gym, coach and nutritionist',
      () {
    for (final ProviderKind kind in <ProviderKind>[
      ProviderKind.gym,
      ProviderKind.coach,
      ProviderKind.nutritionist,
    ]) {
      final Set<String> keys =
          grantsFor(kind).map((ProviderGrant g) => g.key).toSet();
      for (final ProviderGrant g in sharedGrants) {
        expect(keys, contains(g.key),
            reason: '${kind.name} is missing ${g.key}');
      }
    }
    // A supplements provider has no store, so no products switch and no
    // orders switch. What it does have is its page, its photo, its ads and its
    // community, and the ads switch is the same one a gym uses.
    final Set<String> supplements = grantsFor(ProviderKind.supplements)
        .map((ProviderGrant g) => g.key)
        .toSet();
    expect(supplements, contains('offers'));
    expect(supplements, isNot(contains('catalog')));
    expect(supplements, isNot(contains('orders')));
    // Membership expiry is a gym idea; a seller has no subscriptions to chase.
    expect(supplements, isNot(contains('expiring')));
  });

  testWidgets('the panel says what each type has, and follows a switch',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    tester.view.physicalSize = const Size(430, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AdminDashboardScreen(api: api)));
    await _settle(tester);

    // Sections start closed, so the grants panel is opened before it is read.
    await tester.tap(find.text('الصلاحيات'));
    await _settle(tester);

    // Two gyms are on the platform and only one of them has offers on, so the
    // panel says "1 من 2" rather than claiming the type has offers.
    expect(find.text('كتابة العروض · 1 من 2'), findsOneWidget);
    expect(find.text('الأسعار · مقفول'), findsWidgets);

    // The owner switches prices on for that gym; the panel follows.
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    // A new screen instance, so the dashboard is read again after the switch.
    await tester
        .pumpWidget(_app(AdminDashboardScreen(key: UniqueKey(), api: api)));
    await _settle(tester);
    await tester.tap(find.text('الصلاحيات'));
    await _settle(tester);
    expect(find.text('الأسعار · 1 من 2'), findsOneWidget);
  });
}

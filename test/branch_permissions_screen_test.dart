// Item 7, the route: gym page → الفروع → a branch → its permissions, with the
// branch's open state as its own fact.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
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

  testWidgets('the branch row opens the branch and its switches narrow it', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'branches', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    final Finder row = find.byKey(const Key('gym-branch-iron-zamalek'));
    await tester.scrollUntilVisible(row, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(row);
    await _settle(tester);

    // The branch's own screen: its open state, then the capabilities the gym
    // itself has.
    expect(find.text('صلاحيات الفرع'), findsOneWidget);
    expect(find.text('حالة الفرع'), findsOneWidget);

    final Finder prices = find.byKey(const Key('branch-grant-prices'));
    await tester.ensureVisible(prices);
    await tester.pump();
    await tester.tap(prices);
    await _settle(tester);

    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-zamalek', grant: 'prices'),
        isFalse);
    // The other branch is untouched.
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-maadi', grant: 'prices'),
        isTrue);
  });

  testWidgets('a capability the gym does not have is not offered at the branch',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'branches', enabled: true);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: false);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    final Finder row = find.byKey(const Key('gym-branch-iron-zamalek'));
    await tester.scrollUntilVisible(row, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(row);
    await _settle(tester);

    expect(find.byKey(const Key('branch-grant-prices')), findsNothing);
    expect(find.byKey(const Key('branch-grant-offers')), findsOneWidget);
  });
}

// «بيخلص قريب» is a count until the owner opens that capability. With it open
// the number opens the members it counts.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/expiring_members_screen.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/models/expiring_member.dart';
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
  test('with the capability closed the list is empty, not a refusal to read',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    expect(await api.expiringMembers('iron-house'), isEmpty);
  });

  test('with it open the gym sees the members close to their last day',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'expiring', enabled: true);
    final List<ExpiringMember> rows = await api.expiringMembers('iron-house');
    expect(rows, isNotEmpty);
    for (final ExpiringMember m in rows) {
      expect(m.name, isNotEmpty);
      expect(m.lastDay.isBefore(DateTime.now().add(const Duration(days: 15))),
          isTrue);
    }
  });

  testWidgets('the count opens the list once the capability is open',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Closed, and the statistics section closed with it: there is no number
    // and no door, rather than a count the owner never granted.
    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);
    expect(find.text('بيخلص قريب'), findsNothing);
    expect(find.byType(ExpiringMembersScreen), findsNothing);

    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'expiring', enabled: true);
    await tester
        .pumpWidget(_app(GymDashboardScreen(key: UniqueKey(), api: api)));
    await _settle(tester);
    await tester.tap(find.text('بيخلص قريب'));
    await _settle(tester);
    expect(find.byType(ExpiringMembersScreen), findsOneWidget);
  });
}

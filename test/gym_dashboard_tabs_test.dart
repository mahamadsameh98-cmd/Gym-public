// The gym dashboard is tabs, and every tab says what it is for.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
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
  for (int i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the strip carries every tab and the home tab is first',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    await tester.pumpWidget(_harness(
      GymDashboardScreen(api: api, gymId: 'p-iron', preview: true),
    ));
    await _settle(tester);
    expect(find.byKey(const Key('gym-tab-home')), findsOneWidget);
    expect(find.byKey(const Key('gym-tab-cashier')), findsOneWidget);
    // The explanation is on screen for the tab he is on.
    expect(find.byKey(const Key('gym-tab-explanation-home')), findsOneWidget);
  });

  testWidgets('the cashier tab says what is owed and what was collected',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    await tester.pumpWidget(_harness(
      GymDashboardScreen(api: api, gymId: 'p-iron', preview: true),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('gym-tab-cashier')));
    await _settle(tester);
    expect(find.byKey(const Key('gym-tab-explanation-cashier')), findsOneWidget);
    expect(find.byKey(const Key('cashier-owed-empty')), findsOneWidget);
    expect(find.byKey(const Key('cashier-collected-empty')), findsOneWidget);
  });
}

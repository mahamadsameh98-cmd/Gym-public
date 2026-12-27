// The tab row is the platform's setting for that gym, not a list the screen
// decides for itself, and a tab with nothing behind it says so.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_dash_tab_settings_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_shell_screen.dart';
import 'package:gym_reach/models/gym_dash_tab.dart';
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

  testWidgets('only the tabs the platform turned on are drawn',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MemoryGymDashTabSettingsStore store = MemoryGymDashTabSettingsStore()
      ..rows['iron-house'] = const GymDashTabSettings(
        enabled: <GymDashTab>{GymDashTab.home, GymDashTab.clients},
        decidedBy: 'المالك',
      );
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      gymTabSettingsStore: store,
    );

    await tester.pumpWidget(_app(GymShellScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);

    expect(find.byKey(const Key('gym-tab-home')), findsOneWidget);
    expect(find.byKey(const Key('gym-tab-clients')), findsOneWidget);
    // A tab the platform did not turn on is not there at all.
    expect(find.byKey(const Key('gym-tab-scan')), findsNothing);
    expect(find.byKey(const Key('gym-tab-revenue')), findsNothing);
    // Home is the landing tab, with its cards and the entry log.
    expect(find.byKey(const Key('gym-stat-client')), findsOneWidget);
    expect(find.byKey(const Key('gym-history-empty')), findsOneWidget);
    // The two figures with a record behind them agree with it: two members are
    // inside the seven days, and the log is empty so nobody is counted inside.
    expect(
      find.descendant(
        of: find.byKey(const Key('gym-stat-expiring')),
        matching: find.text('2'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('gym-stat-today')),
        matching: find.text('0'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('clients lists the members and filters to the last seven days',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(GymShellScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('gym-tab-clients')));
    await _settle(tester);

    // The seeded members are there, with the days they have left.
    expect(find.byKey(const Key('client-row-m-1')), findsOneWidget);

    // The filter row scrolls sideways; bring the last chip into view.
    await tester.drag(
        find.byKey(const Key('clients-filter-all')), const Offset(-220, 0));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('clients-filter-expiring')));
    await _settle(tester);
    // Only the ones inside the last seven days survive the filter.
    expect(find.byKey(const Key('client-row-m-2')), findsOneWidget);
    expect(find.byKey(const Key('client-row-m-1')), findsNothing);
    expect(find.byKey(const Key('clients-message-all')), findsOneWidget);
  });

  testWidgets('a tab with nothing behind it says so', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(GymShellScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);
    // A tab near the start of the row, so it is on screen without scrolling.
    await tester.tap(find.byKey(const Key('gym-tab-team')));
    await _settle(tester);
    expect(find.text('الشاشة دي لسه بتتبني.'), findsOneWidget);
  });
}

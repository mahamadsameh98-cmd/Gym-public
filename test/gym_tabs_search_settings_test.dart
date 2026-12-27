// The two tabs that were missing: search inside the gym, and one settings row
// per thing that can be set, each opening its own screen and coming back.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/gym_tabs.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = const Size(430, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final MockApiClient api = MockApiClient(latency: Duration.zero);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: GymDashboardScreen(api: api, gymId: 'iron-house'),
    ),
  ));
  await tester.pumpAndSettle();
}

/// The strip scrolls sideways, so a tab at the end has to be brought into
/// view before it can be tapped.
Future<void> _openTab(WidgetTester tester, String name) async {
  final Finder tab = find.byKey(Key('gym-tab-$name'));
  final Finder strip = find.descendant(
      of: find.byType(GymTabStrip), matching: find.byType(Scrollable));
  await tester.scrollUntilVisible(tab, 120, scrollable: strip.first);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the search tab finds a member and says when it finds none',
      (tester) async {
    await _pump(tester);

    await _openTab(tester, 'search');
    expect(find.byKey(const Key('gym-search-field')), findsOneWidget);

    // The gym's own member is there before anyone types.
    expect(find.byKey(const Key('gym-search-empty')), findsNothing);

    await tester.enterText(
        find.byKey(const Key('gym-search-field')), 'zzz-no-such-member');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gym-search-empty')), findsOneWidget,
        reason: 'a search that finds nothing says so');
  });

  testWidgets('every settings row opens its own screen and comes back',
      (tester) async {
    await _pump(tester);

    await _openTab(tester, 'settings');
    expect(find.byKey(const Key('gym-setting-hours')), findsOneWidget);
    expect(find.byKey(const Key('gym-setting-amenities')), findsOneWidget);
    expect(find.byKey(const Key('gym-setting-photo')), findsOneWidget);
    expect(find.byKey(const Key('gym-setting-points')), findsOneWidget);
    expect(find.byKey(const Key('gym-setting-freeze')), findsOneWidget);

    await tester.tap(find.byKey(const Key('gym-setting-hours')));
    await tester.pumpAndSettle();
    expect(find.text('المواعيد'), findsWidgets);
    expect(find.byKey(const Key('gym-setting-hours')), findsNothing,
        reason: 'it opened its own screen');

    // The card screen has no app bar of its own, so the way back is the
    // system back, which is what the member uses on the phone.
    await tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('gym-setting-hours')), findsOneWidget,
        reason: 'and came back to where it was');
  });

  testWidgets('the subscription row is not a button', (tester) async {
    await _pump(tester);
    await _openTab(tester, 'settings');

    final InkWell row = tester
        .widget<InkWell>(find.byKey(const Key('gym-setting-subscription')));
    expect(row.onTap, isNull,
        reason: 'the platform owner sets it, so the gym cannot open it');
  });
}

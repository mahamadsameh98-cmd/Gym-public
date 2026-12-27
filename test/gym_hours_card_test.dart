// The gym sets a branch's men's and women's hours on its dashboard, and the
// member's gym page reads both.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/models/gym.dart';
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

  testWidgets('the gym saves both windows for one branch', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 5200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'hours', enabled: true);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    final Finder save = find.byKey(const Key('gym-hours-save-iron-zamalek'));
    await tester.scrollUntilVisible(save, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(
        find.byKey(const Key('gym-hours-men-open-iron-zamalek')), '6');
    await tester.enterText(
        find.byKey(const Key('gym-hours-men-close-iron-zamalek')), '23');
    await tester.enterText(
        find.byKey(const Key('gym-hours-women-open-iron-zamalek')), '13');
    await tester.enterText(
        find.byKey(const Key('gym-hours-women-close-iron-zamalek')), '17');
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await _settle(tester);

    final GymProfile profile = await api.gymProfile('iron-house');
    final GymBranch branch =
        profile.branches.firstWhere((GymBranch b) => b.id == 'iron-zamalek');
    expect(branch.opensAt, '6 ص');
    expect(branch.closesAt, '11 م');
    expect(branch.womenHours, '1 م - 5 م');
  });

  testWidgets('half a women\'s window is refused with a reason', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 5200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'hours', enabled: true);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    final Finder save = find.byKey(const Key('gym-hours-save-iron-zamalek'));
    await tester.scrollUntilVisible(save, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.enterText(
        find.byKey(const Key('gym-hours-men-open-iron-zamalek')), '6');
    await tester.enterText(
        find.byKey(const Key('gym-hours-men-close-iron-zamalek')), '23');
    await tester.enterText(
        find.byKey(const Key('gym-hours-women-open-iron-zamalek')), '13');
    await tester.ensureVisible(save);
    await tester.pump();
    await tester.tap(save);
    await _settle(tester);

    expect(find.textContaining('الساعتين مع بعض'), findsOneWidget);
    final GymProfile profile = await api.gymProfile('iron-house');
    final GymBranch branch =
        profile.branches.firstWhere((GymBranch b) => b.id == 'iron-zamalek');
    expect(branch.womenHours, '');
  });
}

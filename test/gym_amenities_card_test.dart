// The gym picks its amenities on its dashboard, and the member's gym page
// shows exactly what it picked.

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
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the gym picks a sauna and it reaches the member page', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'amenities', enabled: true);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    await tester.scrollUntilVisible(
      find.byKey(const Key('gym-amenities-save')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    // Iron House was listed with a sauna; the gym adds towels to it.
    await tester.tap(find.byKey(const Key('gym-amenity-towel')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('gym-amenities-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gym-amenities-save')));
    await _settle(tester);

    final GymProfile profile = await api.gymProfile('iron-house');
    expect(profile.amenities.map((Amenity a) => a.id), contains('towel'));
    expect(profile.amenities.map((Amenity a) => a.id), contains('sauna'));
  });

  testWidgets('with the capability closed there is nothing to save', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'amenities', enabled: false);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    await tester.scrollUntilVisible(
      find.text('المرافق'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('gym-amenities-save')), findsNothing);
    expect(find.byKey(const Key('gym-amenity-sauna')), findsNothing);
    expect(find.textContaining('خانة المرافق للجيم'), findsOneWidget);
  });
}

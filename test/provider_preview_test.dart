// The owner previews a gym's own dashboard from that gym's page, sees the same
// switches the gym has, and the action boundary refuses after a revocation.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the gym page opens a visibly-preview dashboard', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderDetailScreen(api: api, providerId: 'p-iron'),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('provider-preview')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('provider-preview')));
    await tester.pumpAndSettle();

    expect(find.byType(GymDashboardScreen), findsOneWidget);
    expect(find.textContaining('معاينة'), findsOneWidget,
        reason: 'a preview has to say it is a preview');
  });

  test('after the owner revokes offers, the gym cannot write one anyway',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'offers', enabled: false);

    await expectLater(
      api.createAd(
        gymId: 'iron-house',
        headline: 'عرض',
        offer: 'عرض',
        target: AdTarget.gym,
        targetRef: 'iron-house',
      ),
      throwsA(isA<Exception>()),
      reason: 'the boundary refuses, not just the button',
    );
  });
}

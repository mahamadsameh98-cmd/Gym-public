// The panel shows four entries, each opens its own list, and the preview cannot
// change anything through the gym's own action buttons.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/admin_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

void main() {
  testWidgets('the panel shows one entry per role and opens that role list',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    tester.view.physicalSize = const Size(430, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AdminDashboardScreen(api: api)));
    await tester.pumpAndSettle();

    // The role rows live in the providers section, and sections start closed.
    await tester.tap(find.text('المقدمين'));
    await tester.pumpAndSettle();

    for (final ProviderKind kind in ProviderKind.values) {
      // The shared three also appear in the permissions glance below the rows.
      expect(find.text(kindTitle(kind)), findsWidgets);
    }
    // The provider rows themselves are not on the panel any more.
    expect(find.text('أيرون هاوس'), findsNothing);

    await tester.tap(find.text('المكملات'));
    await tester.pumpAndSettle();
    expect(find.byType(ProviderListScreen), findsOneWidget);
    expect(find.text('فيتا سبورت'), findsOneWidget);
    // Only that role: a gym does not appear in the supplements list.
    expect(find.text('أيرون هاوس'), findsNothing);
  });

  testWidgets('preview action buttons do not change the gym data',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final int before = (await api.gymDashboard('iron-house')).checkInsToday;

    await tester.pumpWidget(_app(GymDashboardScreen(api: api, preview: true)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('سجّل دخول بالموبايل'));
    await tester.pumpAndSettle();

    expect(find.textContaining('دي معاينة'), findsOneWidget,
        reason: 'the preview says why it did nothing');
    final int after = (await api.gymDashboard('iron-house')).checkInsToday;
    expect(after, before, reason: 'a preview must not write');
  });
}

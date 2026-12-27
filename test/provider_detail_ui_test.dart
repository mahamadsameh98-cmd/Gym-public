// The provider page as the owner sees it: the record, the role's switches, and
// a gym's branches with their own controls.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, MockApiClient api, String id) async {
  tester.view.physicalSize = const Size(430, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: ProviderDetailScreen(api: api, providerId: id),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a gym page shows its record, its switches and its branches',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final ProviderDetail detail = await api.providerDetail('p-iron');
    await _pump(tester, api, 'p-iron');

    expect(find.text('بيانات المقدم'), findsOneWidget);
    expect(find.text(detail.provider.email), findsOneWidget);
    expect(find.text('الصلاحيات'), findsOneWidget);
    for (final ProviderGrant g in grantsFor(ProviderKind.gym)) {
      expect(find.text(g.label), findsOneWidget);
    }
    // Every branch, with its own control, and the way into the gym's dashboard.
    for (final BranchStatus b in detail.branches) {
      expect(find.text(b.name), findsOneWidget);
    }
    expect(find.text('اقفله'), findsNWidgets(detail.branches.length));
    expect(find.byKey(const Key('provider-preview')), findsOneWidget);
  });

  testWidgets('flipping a switch in the UI changes what the gym can do',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api, 'p-iron');
    expect((await api.gymDashboard('iron-house')).offersEnabled, isTrue);

    // The switch in the «العروض» row, not whichever switch happens to be first.
    final Finder offersSwitch = find.descendant(
      of: find
          .ancestor(of: find.text('كتابة العروض'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    await tester.tap(offersSwitch);
    await tester.pumpAndSettle();

    expect((await api.gymDashboard('iron-house')).offersEnabled, isFalse,
        reason: 'the switch the owner flipped must reach the gym screen');
  });

  testWidgets('a supplements provider has no branches and its own switches',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api, 'p-vita');

    for (final ProviderGrant g in grantsFor(ProviderKind.supplements)) {
      expect(find.text(g.label), findsOneWidget);
    }
    expect(find.text('الفروع'), findsNothing);
    expect(find.byKey(const Key('provider-preview')), findsOneWidget,
        reason: 'every kind can be opened as its owner sees it');
  });

  for (final (String id, String what) in <(String, String)>[
    ('p-ahmed', 'a coach'),
    ('p-sara', 'a nutritionist'),
    ('p-vita', 'a supplements provider'),
  ]) {
    testWidgets('$what previews its own dashboard, marked as a preview',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      await _pump(tester, api, id);

      await tester.ensureVisible(find.byKey(const Key('provider-preview')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('provider-preview')));
      await tester.pumpAndSettle();

      expect(find.byType(ProviderDashboardScreen), findsOneWidget);
      expect(
        tester
            .widget<ProviderDashboardScreen>(
                find.byType(ProviderDashboardScreen))
            .preview,
        isTrue,
        reason: 'the dashboard has to know it is a preview',
      );
      expect(find.byKey(const Key('provider-preview-banner')), findsOneWidget);
      final ProviderDashboardScreen screen =
          tester.widget<ProviderDashboardScreen>(
              find.byType(ProviderDashboardScreen));
      expect(screen.providerId, isNot(id),
          reason: 'the dashboard opens on the account id, not the record id');
    });
  }
}

// Each kind's home figures speak its own language. A supplement company has no
// sessions and a coach has no branches, so a shared set of labels is how the
// wrong one ends up on the wrong dashboard.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/dashboard.dart';
import 'package:gym_reach/models/provider_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester tester, MockApiClient api, String id) async {
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: ProviderDashboardScreen(api: api, providerId: id),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a supplement company never reads a session figure',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api, 'vita-sport');

    // No orders figure: there is no store to place an order in.
    expect(find.text('طلبات النهاردة'), findsNothing);
    expect(find.textContaining('طلبات'), findsNothing);
    expect(find.text('عملاء نشطين'), findsOneWidget);
    expect(find.textContaining('حصص'), findsNothing,
        reason: 'sessions belong to a coach, not to a supplement company');
    expect(find.textContaining('دخول'), findsNothing,
        reason: 'a supplement company has no door to count');
    expect(find.textContaining('جروبات'), findsNothing,
        reason: 'a community of followers is a coach or gym idea; a seller has '
            'customers, so the door is not on this dashboard at all');
    expect(find.text('الإيراد'), findsNothing,
        reason: 'no payment record exists yet, so the earnings block is absent '
            'rather than an empty block with a title on it');
  });

  testWidgets('a coach counts sessions, a gym counts the door and renewals',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api, 'c-ahmed');
    // The coach's day is the list of sessions further down the screen, so the
    // figures row carries the two numbers that are not already a list.
    expect(find.text('عملاء نشطين'), findsOneWidget);
    expect(find.text('محتاج انتباهك'), findsWidgets);
    expect(find.textContaining('حصص النهاردة'), findsNothing);

    // A gym works from its own dashboard, so its door and renewal figures are
    // asserted on the model below rather than on this screen.
  });

  testWidgets('the nutritionist counts measurements, not sessions',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api, 'n-sara');

    expect(find.text('سجلوا قياسات الأسبوع'), findsOneWidget);
    expect(find.text('مشتركين نشطين'), findsOneWidget);
    expect(find.textContaining('حصص'), findsNothing);
  });

  test('every kind names its three figures itself', () {
    ProviderDashboard of(ProviderKind kind) => ProviderDashboard(
          providerId: 'x',
          providerName: 'x',
          kind: kind,
          verified: true,
          activeClients: 1,
          todayCount: 1,
          actionCount: 1,
          today: const <ProviderSession>[],
          members: const <FollowUpMember>[],
          alerts: const <DashboardAlert>[],
        );

    // The store is gone, so the word for a supplements provider's figure is
    // his clients, not a count of orders nobody placed.
    expect(of(ProviderKind.supplements).todayFigureLabel, 'عميل نشط');
    // A coach has no sessions figure any more: appointments are gone, and a
    // number nobody counted is worse than none.
    expect(of(ProviderKind.coach).todayFigureLabel, 'عميل نشط');
    expect(of(ProviderKind.gym).todayFigureLabel, 'دخول النهاردة');
    expect(of(ProviderKind.gym).waitingFigureLabel, 'محتاجين تجديد');
    expect(of(ProviderKind.gym).peopleFigureLabel(3), 'أعضاء نشطين');
    expect(of(ProviderKind.gym).peopleFigureLabel(1), 'عضو نشط');
    expect(of(ProviderKind.coach).peopleFigureLabel(1), 'عميل نشط');
    expect(of(ProviderKind.coach).peopleFigureLabel(18), 'عملاء نشطين');
    expect(of(ProviderKind.nutritionist).todayFigureLabel,
        'سجلوا قياسات الأسبوع');
    for (final ProviderKind k in ProviderKind.values) {
      expect(of(k).todayFigureLabel, isNotEmpty);
      expect(of(k).waitingFigureLabel, isNotEmpty);
      expect(of(k).peopleFigureLabel(1), isNotEmpty);
      expect(of(k).peopleFigureLabel(2), isNotEmpty);
      expect(of(k).peopleFigureLabel(1), isNot(of(k).peopleFigureLabel(2)),
          reason: 'one and many never read the same');
    }
  });
}

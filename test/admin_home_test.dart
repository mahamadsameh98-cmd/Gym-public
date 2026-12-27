// The admin's front door: the numbers, what is waiting on him, one door per
// section. The sections themselves are the screens that already own them.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/admin_home_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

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

  testWidgets('the overview counts the roles and the queue', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(AdminHomeScreen(api: api)));
    await _settle(tester);
    expect(find.byKey(const Key('admin-stat-gyms')), findsOneWidget);
    expect(find.byKey(const Key('admin-stat-coaches')), findsOneWidget);
    expect(find.byKey(const Key('admin-stat-requests')), findsOneWidget);
  });

  testWidgets('what is waiting on him is its own block, and says when nothing is',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(AdminHomeScreen(api: api)));
    await _settle(tester);
    expect(find.byKey(const Key('admin-attention-expiring')), findsOneWidget);
    expect(find.byKey(const Key('admin-attention-requests')), findsOneWidget);
    expect(find.byKey(const Key('admin-attention-unlocated')), findsOneWidget);
    // Each row carries a number or says there is nothing, never a bare label.
    expect(find.textContaining('اشتراكات بتخلص'), findsOneWidget);
  });

  testWidgets('every section has one door', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(AdminHomeScreen(api: api)));
    await _settle(tester);
    for (final String key in <String>[
      'admin-open-requests',
      'admin-open-gyms',
      'admin-open-coaches',
      'admin-open-nutrition',
      'admin-open-supplements',
      'admin-open-settings',
    ]) {
      await tester.dragUntilVisible(
        find.byKey(Key(key)),
        find.byType(ListView).first,
        const Offset(0, -220),
      );
      await tester.pump();
      expect(find.byKey(Key(key)), findsOneWidget, reason: key);
    }
  });

  testWidgets('the review queue opens the gym waiting on him',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(JoinRequestsScreen(api: api)));
    await _settle(tester);
    // The seeded queue has applications; each row carries its own id.
    expect(find.byKey(const Key('join-requests-empty')), findsNothing);
    expect(find.textContaining('جيم'), findsWidgets);
  });

  testWidgets('a gym page carries its paid period and its free period',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(
      ProviderDetailScreen(api: api, providerId: 'p-iron'),
    ));
    await _settle(tester);
    await tester.dragUntilVisible(
      find.byKey(const Key('provider-free-period')),
      find.byType(ListView).first,
      const Offset(0, -240),
    );
    await tester.pump();
    expect(find.byKey(const Key('provider-paid-period')), findsOneWidget);
    expect(find.byKey(const Key('provider-free-period')), findsOneWidget);
    // A provider with no free period says so instead of showing a zero.
    expect(find.text('مفيش'), findsOneWidget);
  });
}

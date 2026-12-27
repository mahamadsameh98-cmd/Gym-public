// The flow the owner actually walks: admin -> a role -> a provider -> flip a
// switch -> back -> reopen. The state has to persist and the page has to draw.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/admin_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
/// The admin operations ask the owner record. A test that reviews, suspends or
/// invites is the owner doing it, so it records the owner first; the applicant
/// account it switches back to stays an ordinary account.
const String _ownerAddress = 'member@example.com';

Future<void> _asOwner(MockApiClient api) async {
  await OwnerRecord().set(_ownerAddress);
  await api.setActiveAccount(_ownerAddress, name: 'محمد');
}


Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('owner opens a gym, flips a switch, comes back and reopens',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    tester.view.physicalSize = const Size(430, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AdminDashboardScreen(api: api)));
    await _settle(tester);

    // The role rows live in the providers section, and sections start closed.
    await tester.tap(find.text('المقدمين'));
    await _settle(tester);

    // Into the gyms list from the role row.
    await tester.tap(find.byKey(const Key('admin-role-gym')));
    await _settle(tester);
    expect(find.byType(ProviderListScreen), findsOneWidget);

    // Into one gym's page.
    await tester.tap(find.text('أيرون هاوس').first);
    await _settle(tester);
    expect(find.byType(ProviderDetailScreen), findsOneWidget);
    expect(find.text('الصلاحيات'), findsOneWidget);

    // Flip «الأسعار» on.
    final Finder pricesSwitch = find.descendant(
      of: find
          .ancestor(of: find.text('الأسعار'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(pricesSwitch);
    await tester.pump();
    await tester.tap(pricesSwitch);
    await _settle(tester);

    await _asOwner(api);

    final AdminDashboard after = await api.adminDashboard();
    expect(
      after.providers
          .firstWhere((ManagedProvider p) => p.id == 'p-iron')
          .grantOn('prices'),
      isTrue,
      reason: 'the switch has to reach the record',
    );

    // Back to the list, then reopen the same gym.
    await tester.tap(find.byKey(const Key('screen-header-back')).last);
    await _settle(tester);
    expect(find.byType(ProviderListScreen), findsOneWidget);
    await tester.tap(find.text('أيرون هاوس').first);
    await _settle(tester);

    expect(find.byType(ProviderDetailScreen), findsOneWidget);
    final Finder reopened = find.descendant(
      of: find
          .ancestor(of: find.text('الأسعار'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(reopened).value, isTrue,
        reason: 'the reopened page must show the saved state');
  });

  testWidgets('the same flow holds for a coach and a nutritionist',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    tester.view.physicalSize = const Size(430, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final (String id, String label) in <(String, String)>[
      ('p-ahmed', 'كتابة العروض'),
      ('p-sara', 'كتابة العروض'),
    ]) {
      await tester.pumpWidget(_app(
          ProviderDetailScreen(key: UniqueKey(), api: api, providerId: id)));
      await _settle(tester);
      final Finder sw = find.descendant(
        of: find
            .ancestor(of: find.text(label), matching: find.byType(Row))
            .first,
        matching: find.byType(Switch),
      );
      await tester.ensureVisible(sw);
      await tester.pump();
      await tester.tap(sw);
      await _settle(tester);
      await _asOwner(api);
      final AdminDashboard d = await api.adminDashboard();
      expect(
        d.providers
            .firstWhere((ManagedProvider p) => p.id == id)
            .grantOn('offers'),
        isTrue,
        reason: '$id switch has to reach the record',
      );
    }
  });

  testWidgets('the suspend button stops the provider and does not open it',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester
        .pumpWidget(_app(ProviderListScreen(api: api, kind: ProviderKind.gym)));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('provider-toggle-p-iron')));
    await _settle(tester);

    // One tap, one effect: the provider is stopped and no page was pushed.
    expect(find.byType(ProviderDetailScreen), findsNothing);
    await _asOwner(api);
    final AdminDashboard d = await api.adminDashboard();
    expect(
      d.providers.firstWhere((ManagedProvider p) => p.id == 'p-iron').active,
      isFalse,
    );
  });
}

// The owner finds a provider by the number it registered with, and its page
// shows the name, the address and the number together.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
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
  test('every seeded provider registered with a number', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    await _asOwner(api);
    final AdminDashboard d = await api.adminDashboard();
    for (final ManagedProvider p in d.providers) {
      expect(p.phone, isNotEmpty, reason: '${p.name} has no number');
    }
  });

  testWidgets('searching the gym list by number finds that gym',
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
    expect(find.text('أيرون هاوس'), findsOneWidget);
    expect(find.text('جيم النخبة'), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('provider-search')), '01001234567');
    await _settle(tester);

    expect(find.text('أيرون هاوس'), findsOneWidget);
    expect(find.text('جيم النخبة'), findsNothing);
  });

  testWidgets('the provider page shows the name, the address and the number',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    tester.view.physicalSize = const Size(430, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester
        .pumpWidget(_app(ProviderDetailScreen(api: api, providerId: 'p-iron')));
    await _settle(tester);

    expect(find.text('أيرون هاوس'), findsWidgets);
    expect(find.text('iron.house@gymreach.test'), findsOneWidget);
    // The number is one left-to-right run so its digits stay in order inside a
    // right-to-left line.
    expect(find.textContaining('01001234567'), findsOneWidget);
    expect(find.text('رقم التسجيل'), findsOneWidget);
  });
}

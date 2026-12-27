// The owner's route to a provider's permissions: the glance is a door, and the
// list says what each provider can do before he opens it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/admin_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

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
  testWidgets('a capability in the glance opens that kind of provider',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    tester.view.physicalSize = const Size(430, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AdminDashboardScreen(api: api)));
    await _settle(tester);

    // The grants panel is inside a section, and sections start closed.
    await tester.tap(find.text('الصلاحيات'));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('grant-coverage-offers-gym')).first);
    await _settle(tester);
    expect(find.byType(ProviderListScreen), findsOneWidget);
    // The list is the gyms, and the row says what is open on it.
    expect(find.textContaining('مفتوح: '), findsWidgets);
    expect(find.textContaining('كتابة العروض'), findsWidgets);

    // And the row opens the page where each permission has its switch.
    await tester.tap(find.text('أيرون هاوس').first);
    await _settle(tester);
    expect(find.byType(ProviderDetailScreen), findsOneWidget);
    expect(find.text('الصلاحيات'), findsOneWidget);
  });
}

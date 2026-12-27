// A supplements provider runs ads on its own page, and writes them with the
// gym's composer rather than a second one.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_ad_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_ads_screen.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a supplements provider has an ads entry of its own',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(
      _harness(ProviderDashboardScreen(api: api, providerId: 'vita-sport')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final Finder entry = find.byKey(const Key('provider-ads-open'));
    await tester.dragUntilVisible(
      entry,
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pump();
    expect(entry, findsOneWidget);
  });

  testWidgets('the entry opens the gym composer under the provider type',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _harness(
        ProviderAdsScreen(
          providerId: 'vita-sport',
          enabled: true,
          surfaceNoun: 'صفحتك',
          store: GymAdStore(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('إعلاناتك على صفحتك'), findsOneWidget);
    expect(find.text('أضف إعلان'), findsOneWidget);
    // The copy says «صفحتك», not «جيمك»: a supplements provider has no gym.
    expect(find.textContaining('على صفحتك بس'), findsOneWidget);
    expect(find.textContaining('صفحة صفحتك'), findsNothing);
  });
}

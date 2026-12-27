// Item 8, the numbers: «الإحصائيات والإيراد» gates the النهاردة section and the
// dashboard numbers, and the money line shows what was really collected.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('with the capability open the numbers are on the dashboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'stats', enabled: true);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    expect(find.text('النهاردة'), findsOneWidget);
    expect(find.text('داخلين النهاردة'), findsOneWidget);
    expect(find.text('أعضاء نشطين'), findsOneWidget);
    expect(
        find.textContaining('الخانة مقفولة دلوقتي، فمفيش أرقام'), findsNothing);
  });

  testWidgets('with the capability closed the numbers are gone, not greyed', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'stats', enabled: false);

    await tester.pumpWidget(_app(GymDashboardScreen(api: api)));
    await _settle(tester);

    expect(find.text('داخلين النهاردة'), findsNothing);
    expect(find.text('أعضاء نشطين'), findsNothing);
    expect(find.text('النهاردة'), findsNothing);
    expect(find.textContaining('الخانة مقفولة دلوقتي، فمفيش أرقام'),
        findsOneWidget);
  });
}

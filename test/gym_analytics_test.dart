import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_analytics_screen.dart';
import 'package:gym_reach/models/gym_analytics.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the numbers are counts over booking records, and say how many',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final GymAnalytics a = await api.gymAnalytics('iron-house');
    expect(a.newMembersByMonth.length, 6);
    expect(a.periodsCounted, greaterThan(0));
    // Every member counted as active holds a period that has not run out.
    expect(a.activeMembers, lessThanOrEqualTo(a.periodsCounted));
    // Growth is a count of the same records, so it can never exceed them.
    final int grown = a.newMembersByMonth
        .fold<int>(0, (int sum, GymCount c) => sum + c.value);
    expect(grown, lessThanOrEqualTo(a.periodsCounted));
    // A branch only appears when somebody holds a period bought there.
    for (final GymCount b in a.membersByBranch) {
      expect(b.value, greaterThan(0));
    }
  });

  testWidgets('the screen draws what the records say, and names what they cannot',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: GymAnalyticsScreen(api: api, gymId: 'iron-house'),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('أرقام الجيم'), findsOneWidget);
    expect(find.text('أعضاء جداد'), findsOneWidget);
    expect(find.text('الأعضاء على الفروع'), findsOneWidget);
    expect(find.text('رجوع الأعضاء'), findsOneWidget);
    // The two the records cannot answer are named, not drawn as a zero.
    expect(find.textContaining('مفيش سجل تحصيل'), findsOneWidget);
  });
}

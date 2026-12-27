import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_dashboard_screen.dart';
import 'package:gym_reach/features/inbody/inbody_history_screen.dart';
import 'package:gym_reach/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:gym_reach/features/nutrition/food_log_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget home) {
  const AppTokens t = NavyTokens();
  return TokensScope(
    tokens: t,
    child: MaterialApp(theme: buildAppTheme(t), home: home),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the InBody history opens from the member dashboard',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String me = (await api.currentMember()).id;
    // Two confirmed readings: the history and the comparison need two.
    for (int i = 0; i < 2; i++) {
      await api.saveInBodyReading(InBodyReading(
        id: 'r$i',
        memberId: me,
        at: DateTime.now().subtract(Duration(days: 30 - i * 14)),
        values: <InBodyField, InBodyValue>{
          InBodyField.weight: InBodyValue(value: 82.0 - i, confidence: 1),
        },
      ));
    }
    await tester.pumpWidget(_host(
      InBodyDashboardScreen(api: api, memberId: me),
    ));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    final Finder door = find.byKey(const Key('inbody-dashboard-history'));
    await tester.scrollUntilVisible(door, 300);
    expect(door, findsOneWidget);
    await tester.tap(door);
    await tester.pumpAndSettle();
    expect(find.byType(InBodyHistoryScreen), findsOneWidget);
  });

  testWidgets('the food log opens from the nutrition screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_host(NutritionDashboardScreen(api: api)));
    await _settle(tester);
    expect(tester.takeException(), isNull);
    final Finder door = find.byKey(const Key('nutrition-food-log'));
    expect(door, findsOneWidget);
    await tester.tap(door);
    await tester.pumpAndSettle();
    expect(find.byType(FoodLogScreen), findsOneWidget);
  });
}

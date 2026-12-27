// A plan written in grams.
//
// The bug this guards: a meal could only ever be a name, so a member who
// wants to know what he is actually eating got «شوفان باللبن والموز» and
// nothing he could weigh.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:gym_reach/models/nutrition.dart';
import 'package:gym_reach/models/nutrition_plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('an item keeps its name and its grams, and junk is refused', () {
    final PlanItem? item =
        PlanItem.fromJson(<String, Object>{'name': 'شوفان', 'grams': 60});
    expect(item!.name, 'شوفان');
    expect(item.grams, 60);
    expect(PlanItem.fromJson(<String, Object>{'name': '', 'grams': 60}), isNull);
    expect(PlanItem.fromJson(<String, Object>{'name': 'شوفان'}), isNull);
    expect(PlanItem.fromJson(null), isNull);
  });

  test('a meal written as a name only is still a meal', () {
    const PlanMeal shortcut =
        PlanMeal(slot: 'فطار', name: 'فول وطعمية', kcal: 500);
    expect(shortcut.hasItems, isFalse);
    expect(shortcut.items, isEmpty);
  });

  test('the day carries the grams the plan wrote', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final NutritionDay day = await api.nutritionDay();
    final MealEntry first = day.meals.first;
    expect(first.hasItems, isTrue);
    expect(first.items.first.name, 'شوفان');
    expect(first.items.first.grams, 60);
  });

  testWidgets('the member sees the grams under the meal',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: NutritionDashboardScreen(api: MockApiClient(latency: Duration.zero)),
      ),
    ));
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 60));
      tester.takeException();
    }

    expect(find.textContaining('شوفان 60 جرام'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/food/food_catalog.dart';
import 'package:gym_reach/features/food/food_item.dart';
import 'package:gym_reach/features/food/food_search.dart';
import 'package:gym_reach/features/food/meal_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the table shipped in the app parses and is complete', () async {
    final FoodCatalog catalog = await FoodCatalog.load();
    expect(catalog.items.length, greaterThanOrEqualTo(500));

    final Set<String> ids = <String>{};
    final List<String> noKcal = <String>[];
    for (final FoodItem item in catalog.items) {
      expect(item.id, isNotEmpty);
      expect(ids.add(item.id), isTrue, reason: 'duplicate id ${item.id}');
      expect(item.name, isNotEmpty);
      expect(item.synonyms, isNotEmpty, reason: 'no synonyms: ${item.name}');
      expect(item.measures, isNotEmpty, reason: 'no measure: ${item.name}');
      // Salt and water carry no calories, and that is the true number. Anything
      // else at zero is a row that lost its macros on the way in.
      if (item.per100.kcal <= 0) {
        noKcal.add(item.name);
      }
      expect(item.per100.kcal, lessThan(950));
      expect(item.categoryName, isNotEmpty);
      if (item.computed) {
        expect(item.recipe, isNotEmpty,
            reason: 'computed dish without a recipe: ${item.name}');
      }
    }
    expect(noKcal.length, lessThanOrEqualTo(3), reason: 'no kcal: $noKcal');
    expect(catalog.table.categories.length, greaterThanOrEqualTo(10));
  });

  test('the Egyptian dishes are in the table and searchable in Arabic', () async {
    final FoodCatalog catalog = await FoodCatalog.load();
    for (final String query in <String>['كشري', 'ملوخية', 'فول', 'طعمية', 'كشرى']) {
      expect(searchFoods(catalog.items, query), isNotEmpty,
          reason: 'no result for $query');
    }
  });

  test('a full day can be built from the real table', () async {
    final FoodCatalog catalog = await FoodCatalog.load();
    final MealPlan plan = buildMealPlan(
      items: catalog.items,
      goal: PlanGoal.keep,
      targetKcal: 2000,
    );
    expect(plan.meals.every((PlanMeal m) => m.lines.isNotEmpty), isTrue);
    expect(plan.kcal, greaterThan(1500));
  });
}

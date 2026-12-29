// The plan against the real table, for every goal and every target the screen
// offers: no meal may come back empty, and the day has to land near the number
// the member chose. A plan that leaves dinner at a tomato is not a plan.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/food/food_catalog.dart';
import 'package:gym_reach/features/food/meal_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every goal and target builds a full day from the real table', () async {
    final FoodCatalog catalog = await FoodCatalog.load();
    for (final PlanGoal goal in PlanGoal.values) {
      for (final int target in goal.targets) {
        final MealPlan plan = buildMealPlan(
          items: catalog.items,
          goal: goal,
          targetKcal: target,
        );
        for (final PlanMeal meal in plan.meals) {
          expect(meal.lines, isNotEmpty,
              reason: '${goal.label} $target: ${meal.name} is empty');
          expect(meal.kcal, greaterThan(meal.target * 0.5),
              reason: '${goal.label} $target: ${meal.name} is thin '
                  '(${meal.kcal} of ${meal.target})');
        }
        expect(plan.shortfall.abs(), lessThan(target * 0.12),
            reason: '${goal.label} $target totals ${plan.kcal}');
        // ignore: avoid_print
        print('${goal.label} $target -> ${plan.kcal.round()} kcal, '
            '${plan.meals.map((PlanMeal m) => '${m.name} ${m.kcal.round()}').join(', ')}');
      }
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/food/food_item.dart';
import 'package:gym_reach/features/food/meal_plan.dart';

FoodItem _food(
  String id,
  String category,
  double kcal,
  double grams, {
  String name = 'صنف',
}) =>
    FoodItem(
      id: id,
      name: '$name $id',
      synonyms: const <String>[],
      category: category,
      categoryName: category,
      per100: FoodMacros(
        kcal: kcal,
        protein: kcal * 0.05,
        fat: kcal * 0.03,
        carb: kcal * 0.1,
        fiber: 1,
      ),
      measures: <FoodMeasure>[FoodMeasure(label: 'طبق', grams: grams)],
      computed: false,
      sourceId: 'x',
      credit: 'x',
      recipe: const <RecipeLine>[],
      searchName: '$name $id',
      searchSynonyms: '',
    );

List<FoodItem> _table() => <FoodItem>[
      for (int i = 0; i < 6; i++)
        _food('d$i', 'dish', 120 + i * 40, 300, name: 'طبق'),
      for (int i = 0; i < 6; i++)
        _food('m$i', 'meat', 150 + i * 50, 120, name: 'لحمة'),
      for (int i = 0; i < 6; i++)
        _food('v$i', 'vegetable', 20 + i * 10, 200, name: 'خضار'),
      for (int i = 0; i < 6; i++)
        _food('f$i', 'fruit', 50 + i * 15, 150, name: 'فاكهة'),
      for (int i = 0; i < 6; i++)
        _food('n$i', 'nut', 300 + i * 40, 30, name: 'مكسرات'),
      for (int i = 0; i < 6; i++)
        _food('g$i', 'grain', 200 + i * 30, 100, name: 'عيش'),
      for (int i = 0; i < 6; i++)
        _food('y$i', 'dairy', 60 + i * 20, 200, name: 'زبادي'),
      for (int i = 0; i < 6; i++)
        _food('s$i', 'sweet', 400 + i * 20, 40, name: 'حلو'),
    ];

void main() {
  test('a plan has one meal for each slot of the goal', () {
    final MealPlan plan = buildMealPlan(
      items: _table(),
      goal: PlanGoal.keep,
      targetKcal: 2000,
    );
    expect(plan.meals.length, 4);
    expect(plan.meals.map((PlanMeal m) => m.name), <String>[
      'فطار',
      'غدا',
      'عشا',
      'سناك',
    ]);
  });

  test('no food appears twice in one day', () {
    final MealPlan plan = buildMealPlan(
      items: _table(),
      goal: PlanGoal.gain,
      targetKcal: 2800,
    );
    final List<String> ids = <String>[
      for (final PlanMeal meal in plan.meals)
        for (final PlanLine line in meal.lines) line.item.id,
    ];
    expect(ids.toSet().length, ids.length);
  });

  test('an excluded food never reaches the plan', () {
    final MealPlan plan = buildMealPlan(
      items: _table(),
      goal: PlanGoal.lose,
      targetKcal: 1800,
      excluded: <String>{'d0', 'd1', 'm0'},
    );
    final List<String> ids = <String>[
      for (final PlanMeal meal in plan.meals)
        for (final PlanLine line in meal.lines) line.item.id,
    ];
    expect(ids, isNot(contains('d0')));
    expect(ids, isNot(contains('m0')));
    expect(plan.excludedCount, 3);
  });

  test('the same seed builds the same day', () {
    final MealPlan a = buildMealPlan(
        items: _table(), goal: PlanGoal.keep, targetKcal: 2000);
    final MealPlan b = buildMealPlan(
        items: _table(), goal: PlanGoal.keep, targetKcal: 2000);
    expect(
      <String>[
        for (final PlanMeal meal in a.meals)
          for (final PlanLine line in meal.lines) line.item.id
      ],
      <String>[
        for (final PlanMeal meal in b.meals)
          for (final PlanLine line in meal.lines) line.item.id
      ],
    );
  });

  test('the day lands near the target it was given', () {
    final MealPlan plan = buildMealPlan(
      items: _table(),
      goal: PlanGoal.keep,
      targetKcal: 2000,
    );
    expect(plan.kcal, greaterThan(2000 * 0.75));
    expect(plan.kcal, lessThan(2000 * 1.1));
  });

  test('a table that cannot fill the target says so instead of pretending', () {
    final MealPlan plan = buildMealPlan(
      items: <FoodItem>[_food('only', 'vegetable', 25, 100)],
      goal: PlanGoal.keep,
      targetKcal: 2400,
    );
    expect(plan.isClose, isFalse);
    expect(plan.shortfall, greaterThan(0));
    // A vegetable is not breakfast, so that meal stays empty and the screen
    // says why instead of inventing a plate.
    expect(plan.meals.any((PlanMeal m) => m.lines.isEmpty), isTrue);
  });
}

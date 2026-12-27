// A day is complete when every meal written for it is logged, and the numbers
// add up to the target when it is.
//
// The target used to be a number of its own while the meals were written
// separately, so logging every meal landed on 97% and the day looked unfinished
// while it was finished.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/nutrition.dart';

MealEntry _meal(String id, int kcal, {bool done = false}) => MealEntry(
      id: id,
      name: id,
      slot: 'فطار',
      kcal: kcal,
      protein: 30,
      carbs: 50,
      fat: 12,
      done: done,
    );

void main() {
  const CalorieGoal own = CalorieGoal(maintenance: 2200, type: GoalType.cut);

  test('the plan\'s own meals are the day\'s target', () {
    final NutritionDay day = NutritionDay(
      goal: own,
      planTargetKcal: 1900,
      planOwner: 'هبة',
      kcalEaten: 0,
      protein: 0,
      carbs: 0,
      fat: 0,
      meals: <MealEntry>[
        _meal('m1', 400),
        _meal('m2', 800),
        _meal('m3', 700),
      ],
    );
    // The meals add to 1900, and the plan says 1900: one number, not two.
    expect(day.planMealsKcal, 1900);
    expect(day.kcalTarget, 1900);
  });

  test('a plan whose meals fall short of its own number targets the meals', () {
    final NutritionDay day = NutritionDay(
      goal: own,
      planTargetKcal: 1900,
      planOwner: 'هبة',
      kcalEaten: 0,
      protein: 0,
      carbs: 0,
      fat: 0,
      meals: <MealEntry>[_meal('m1', 900), _meal('m2', 950)],
    );
    // 1850 is what the meals reach, so that is the day's target. The old
    // target would have left 50 calories no meal could ever cover.
    expect(day.kcalTarget, 1850);
    expect(day.complete, isFalse);
  });

  test('every meal logged is a complete day, at 100%', () {
    final NutritionDay day = NutritionDay(
      goal: own,
      planTargetKcal: 1900,
      planOwner: 'هبة',
      kcalEaten: 1850,
      protein: 60,
      carbs: 100,
      fat: 24,
      meals: <MealEntry>[
        _meal('m1', 900, done: true),
        _meal('m2', 950, done: true),
      ],
    );
    expect(day.complete, isTrue);
    expect(day.kcalProgress, 1);
    expect(day.kcalLeft, 0);
  });

  test('one meal left reads as unfinished, not as a rounding', () {
    final NutritionDay day = NutritionDay(
      goal: own,
      planTargetKcal: 1900,
      planOwner: 'هبة',
      kcalEaten: 900,
      protein: 30,
      carbs: 50,
      fat: 12,
      meals: <MealEntry>[
        _meal('m1', 900, done: true),
        _meal('m2', 950),
      ],
    );
    expect(day.complete, isFalse);
    expect(day.kcalProgress, lessThan(1));
  });

  test('a day with no plan still counts against his own goal', () {
    const NutritionDay day = NutritionDay(
      goal: own,
      kcalEaten: 1700,
      protein: 0,
      carbs: 0,
      fat: 0,
      meals: <MealEntry>[],
    );
    expect(day.hasPlan, isFalse);
    expect(day.kcalTarget, 1700);
    expect(day.complete, isFalse);
    expect(day.kcalProgress, 1);
  });
}

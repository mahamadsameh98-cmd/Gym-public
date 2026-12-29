/// A day of meals built from the table, on a calorie target.
///
/// The plan is arithmetic, not advice: the goal decides how the day is split,
/// the target decides how much each meal may hold, and every line is a food the
/// member can actually eat with a household measure on it. A food he excluded
/// never appears, and the plan says what it actually totals instead of claiming
/// it hit the target when it did not.
library;

import 'dart:math' as math;

import 'food_item.dart';

enum PlanGoal { lose, keep, gain }

extension PlanGoalCopy on PlanGoal {
  String get label {
    switch (this) {
      case PlanGoal.lose:
        return 'تخسيس';
      case PlanGoal.keep:
        return 'ثبات';
      case PlanGoal.gain:
        return 'زيادة وزن';
    }
  }

  /// How the day is split. A cut puts the food where it is easiest to keep, a
  /// bulk keeps a bigger evening so the extra calories are not all at once.
  List<PlanSlot> get slots {
    switch (this) {
      case PlanGoal.lose:
        return const <PlanSlot>[
          PlanSlot('فطار', 0.30, 'breakfast'),
          PlanSlot('غدا', 0.35, 'lunch'),
          PlanSlot('عشا', 0.25, 'dinner'),
          PlanSlot('سناك', 0.10, 'snack'),
        ];
      case PlanGoal.keep:
        return const <PlanSlot>[
          PlanSlot('فطار', 0.25, 'breakfast'),
          PlanSlot('غدا', 0.35, 'lunch'),
          PlanSlot('عشا', 0.25, 'dinner'),
          PlanSlot('سناك', 0.15, 'snack'),
        ];
      case PlanGoal.gain:
        return const <PlanSlot>[
          PlanSlot('فطار', 0.25, 'breakfast'),
          PlanSlot('غدا', 0.30, 'lunch'),
          PlanSlot('عشا', 0.25, 'dinner'),
          PlanSlot('سناك', 0.20, 'snack'),
        ];
    }
  }

  /// Targets a member can start from, in whole calories.
  List<int> get targets {
    switch (this) {
      case PlanGoal.lose:
        return const <int>[1500, 1800, 2000];
      case PlanGoal.keep:
        return const <int>[2000, 2300, 2600];
      case PlanGoal.gain:
        return const <int>[2500, 2800, 3200];
    }
  }
}

class PlanSlot {
  const PlanSlot(this.name, this.share, this.pool);

  final String name;
  final double share;

  /// Which part of the table this meal may draw from.
  final String pool;
}

class PlanLine {
  const PlanLine({required this.item, required this.measure});

  final FoodItem item;
  final FoodMeasure measure;

  double get grams => measure.grams;

  double get kcal => item.kcalFor(measure);

  FoodMacros get macros => item.per100.scaled(measure.grams);
}

class PlanMeal {
  const PlanMeal({required this.name, required this.lines, required this.target});

  final String name;
  final List<PlanLine> lines;
  final double target;

  double get kcal {
    double sum = 0;
    for (final PlanLine line in lines) {
      sum += line.kcal;
    }
    return sum;
  }
}

class MealPlan {
  const MealPlan({
    required this.goal,
    required this.targetKcal,
    required this.meals,
    required this.excludedCount,
  });

  final PlanGoal goal;
  final int targetKcal;
  final List<PlanMeal> meals;

  /// How many foods the member excluded, so a thin plan explains itself.
  final int excludedCount;

  double get kcal {
    double sum = 0;
    for (final PlanMeal meal in meals) {
      sum += meal.kcal;
    }
    return sum;
  }

  /// Target minus what the table could fill. Zero when the plan landed on it.
  double get shortfall => targetKcal - kcal;

  bool get isClose => shortfall.abs() <= targetKcal * 0.08;

  double get protein {
    double sum = 0;
    for (final PlanMeal meal in meals) {
      for (final PlanLine line in meal.lines) {
        sum += line.macros.protein;
      }
    }
    return sum;
  }
}

const Map<String, Set<String>> _pools = <String, Set<String>>{
  'breakfast': <String>{'dairy', 'legume', 'grain', 'dish', 'fruit', 'nut'},
  'lunch': <String>{'dish', 'meat', 'fish', 'grain', 'vegetable', 'legume'},
  'dinner': <String>{'dish', 'dairy', 'vegetable', 'legume', 'fish', 'grain'},
  'snack': <String>{'fruit', 'nut', 'dairy', 'sweet', 'drink'},
};

/// Build one day. Same seed, same plan: a member who reloads the screen is not
/// handed a different day every time he looks at it.
MealPlan buildMealPlan({
  required List<FoodItem> items,
  required PlanGoal goal,
  required int targetKcal,
  Set<String> excluded = const <String>{},
  int seed = 7,
}) {
  final math.Random random = math.Random(seed + targetKcal + goal.index * 31);
  final Set<String> used = <String>{};
  final List<PlanMeal> meals = <PlanMeal>[];

  for (final PlanSlot slot in goal.slots) {
    final double budget = targetKcal * slot.share;
    final Set<String> pool = _pools[slot.pool] ?? const <String>{};
    final List<FoodItem> candidates = <FoodItem>[
      for (final FoodItem item in items)
        if (pool.contains(item.category) &&
            !excluded.contains(item.id) &&
            !used.contains(item.id) &&
            item.measure.grams > 0 &&
            item.per100.kcal > 0)
          item,
    ];
    final List<PlanLine> lines = <PlanLine>[];
    if (candidates.isNotEmpty) {
      // The main line carries most of the meal: the closest rows to 65% of the
      // budget, and one of the five closest is picked so the day is not the same
      // plate every time.
      candidates.sort((FoodItem a, FoodItem b) => (a.kcalFor(a.measure) -
              budget * 0.65)
          .abs()
          .compareTo((b.kcalFor(b.measure) - budget * 0.65).abs()));
      final int pickWindow = math.min(5, candidates.length);
      final FoodItem main = candidates[random.nextInt(pickWindow)];
      lines.add(PlanLine(item: main, measure: main.measure));
      used.add(main.id);

      // Then fill the rest of the meal, at most two more lines, from foods that
      // are not the same thing again.
      for (int round = 0; round < 2; round++) {
        final double soFar = lines.fold<double>(
            0, (double sum, PlanLine line) => sum + line.kcal);
        final double left = budget - soFar;
        if (left < budget * 0.18) {
          break;
        }
        final List<FoodItem> fillers = <FoodItem>[
          for (final FoodItem item in candidates)
            if (!used.contains(item.id) &&
                item.kcalFor(item.measure) <= left * 1.05 &&
                item.kcalFor(item.measure) >= left * 0.35)
              item,
        ]..sort((FoodItem a, FoodItem b) => b.kcalFor(b.measure).compareTo(
            a.kcalFor(a.measure)));
        if (fillers.isEmpty) {
          break;
        }
        final FoodItem next = fillers[random.nextInt(math.min(3, fillers.length))];
        lines.add(PlanLine(item: next, measure: next.measure));
        used.add(next.id);
      }
    }
    meals.add(PlanMeal(name: slot.name, lines: lines, target: budget));
  }

  return MealPlan(
    goal: goal,
    targetKcal: targetKcal,
    meals: meals,
    excludedCount: excluded.length,
  );
}

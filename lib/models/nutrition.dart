import 'nutrition_plan.dart';

/// Nutrition side of the app: today's targets, the meals logged, and the plans
/// on offer. Plain data; the screens own the presentation.
class MacroTarget {
  const MacroTarget({
    required this.label,
    required this.value,
    required this.target,
    required this.unit,
  });

  final String label;
  final double value;
  final double target;
  final String unit;

  double get progress => target <= 0 ? 0 : (value / target).clamp(0.0, 1.0);

  double get remaining => (target - value).clamp(0.0, target);
}

/// One thing the member ate.
class MealEntry {
  const MealEntry({
    required this.id,
    required this.name,
    required this.slot,
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.done = false,
    this.items = const <PlanItem>[],
  });

  final String id;
  final String name;

  /// Breakfast, lunch, dinner or snack.
  final String slot;
  final int kcal;
  final int protein;
  final int carbs;
  final int fat;
  final bool done;

  /// The meal in grams, when the plan wrote it that way. Empty means the meal
  /// was written as a name, which is a valid plan.
  final List<PlanItem> items;

  bool get hasItems => items.isNotEmpty;

  MealEntry copyWith({bool? done}) => MealEntry(
        id: id,
        name: name,
        slot: slot,
        kcal: kcal,
        protein: protein,
        carbs: carbs,
        fat: fat,
        items: items,
        done: done ?? this.done,
      );
}

/// What the member is chasing.
enum GoalType { cut, maintain, bulk }

extension GoalTypeInfo on GoalType {
  String get label {
    switch (this) {
      case GoalType.cut:
        return 'تنشيف';
      case GoalType.maintain:
        return 'ثبات';
      case GoalType.bulk:
        return 'تضخيم';
    }
  }

  /// Calories added to the maintenance figure.
  int get delta {
    switch (this) {
      case GoalType.cut:
        return -500;
      case GoalType.maintain:
        return 0;
      case GoalType.bulk:
        return 300;
    }
  }

  /// How fast that moves the scale, at 7700 kcal a kilo.
  double get kgPerWeek => delta * 7 / 7700;
}

/// Maintenance figure plus the chosen goal, and the working behind the number
/// so the screen can show it rather than just assert it.
class CalorieGoal {
  const CalorieGoal({required this.maintenance, required this.type});

  final int maintenance;
  final GoalType type;

  int get target => maintenance + type.delta;

  /// The sum, written out the way it would be said. The equation is wrapped in
  /// left-to-right marks, otherwise Arabic layout flips it and 2200 − 500 = 1700
  /// reads as 1700 = 500 − 2200.
  String get sumLine {
    final String sign = type.delta < 0 ? '−' : '+';
    final int abs = type.delta.abs();
    if (abs == 0) {
      return '\u202A$maintenance = $target\u202C سعرة هدفك في اليوم.';
    }
    return '\u202A$maintenance $sign $abs = $target\u202C سعرة هدفك في اليوم.';
  }

  List<String> get working {
    final double kg = type.kgPerWeek.abs();
    final String rate = kg.toStringAsFixed(2);
    switch (type) {
      case GoalType.cut:
        return <String>[
          'حرقك اليومي (سعراتك الأساسية + نشاطك) ≈ $maintenance سعرة.',
          'تنشيف: أقل 500 سعرة في اليوم ≈ $rate كجم في الأسبوع.',
          sumLine,
        ];
      case GoalType.maintain:
        return <String>[
          'حرقك اليومي (سعراتك الأساسية + نشاطك) ≈ $maintenance سعرة.',
          'ثبات: نفس اللي بتحرقه، من غير زيادة ولا نقصان.',
          sumLine,
        ];
      case GoalType.bulk:
        return <String>[
          'حرقك اليومي (سعراتك الأساسية + نشاطك) ≈ $maintenance سعرة.',
          'تضخيم: زيادة 300 سعرة في اليوم ≈ $rate كجم في الأسبوع.',
          sumLine,
        ];
    }
  }
}

/// Today, as the nutrition tab sees it.
class NutritionDay {
  const NutritionDay({
    required this.goal,
    this.planTargetKcal,
    this.planOwner,
    required this.kcalEaten,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.meals,
    this.macroProteinG,
    this.macroCarbG,
    this.macroFatG,
  });

  final double? macroProteinG;
  final double? macroCarbG;
  final double? macroFatG;

  final CalorieGoal goal;

  /// What the nutritionist's active plan says to eat. While a plan is running
  /// this is the day's target, so the tracking screens and the plan cannot
  /// print two different numbers for the same day.
  final int? planTargetKcal;
  final String? planOwner;
  final int kcalEaten;
  final double protein;
  final double carbs;
  final double fat;
  final List<MealEntry> meals;

  bool get hasPlan => planTargetKcal != null;

  /// What the meals written for this day add up to.
  int get planMealsKcal =>
      meals.fold<int>(0, (int sum, MealEntry m) => sum + m.kcal);

  /// The day's target. While a plan is running it is the plan's own total,
  /// because that is the number the meals actually reach: with a separate
  /// target, logging every meal in the plan stopped short of 100% and the day
  /// looked unfinished while it was finished.
  int get kcalTarget =>
      hasPlan && planMealsKcal > 0 ? planMealsKcal : (planTargetKcal ?? goal.target);

  int get kcalLeft => (kcalTarget - kcalEaten).clamp(0, kcalTarget);

  /// Every meal written for the day is logged. The day is complete, whatever
  /// the arithmetic says about the last few calories.
  bool get complete => meals.isNotEmpty && meals.every((MealEntry m) => m.done);

  double get kcalProgress => complete
      ? 1
      : (kcalTarget <= 0 ? 0 : (kcalEaten / kcalTarget).clamp(0.0, 1.0));

  /// Protein, carbs and fat against the day's macro targets.
  ///
  /// There used to be a fixed 40/35/25 split of the calories here, and it was
  /// never about the person: on a 1900 kcal day it asked a 73 kg man for 190 g
  /// of protein. A macro target now comes from whoever owns the day's numbers:
  /// the nutritionist's plan when one is active, otherwise the goal engine.
  /// With no owner there is no target, and the screen says so instead of
  /// inventing one.
  List<MacroTarget> get macros => <MacroTarget>[
        MacroTarget(
          label: 'بروتين',
          value: protein,
          target: macroProteinG ?? 0,
          unit: 'جرام',
        ),
        MacroTarget(
          label: 'كارب',
          value: carbs,
          target: macroCarbG ?? 0,
          unit: 'جرام',
        ),
        MacroTarget(
          label: 'دهون',
          value: fat,
          target: macroFatG ?? 0,
          unit: 'جرام',
        ),
      ];

  /// The day's macro targets, from the plan or the goal engine. Null when
  /// nothing owns them, which reads as "no target", never as a guessed one.
  bool get hasMacroTargets =>
      macroProteinG != null && macroCarbG != null && macroFatG != null;

  NutritionDay copyWith({List<MealEntry>? meals, CalorieGoal? goal}) {
    final List<MealEntry> next = meals ?? this.meals;
    return NutritionDay(
      goal: goal ?? this.goal,
      planTargetKcal: planTargetKcal,
      planOwner: planOwner,
      kcalEaten: next
          .where((MealEntry m) => m.done)
          .fold<int>(0, (int sum, MealEntry m) => sum + m.kcal),
      protein: next
          .where((MealEntry m) => m.done)
          .fold<double>(0, (double sum, MealEntry m) => sum + m.protein),
      carbs: next
          .where((MealEntry m) => m.done)
          .fold<double>(0, (double sum, MealEntry m) => sum + m.carbs),
      fat: next
          .where((MealEntry m) => m.done)
          .fold<double>(0, (double sum, MealEntry m) => sum + m.fat),
      meals: next,
    );
  }
}

/// A plan the member can follow: a day's worth of meals, priced per week.
class MealPlan {
  const MealPlan({
    required this.id,
    required this.name,
    required this.kcal,
    required this.days,
    required this.note,
    required this.price,
    this.premium = false,
  });

  final String id;
  final String name;
  final int kcal;
  final int days;
  final String note;
  final int price;

  /// Premium plans carry the gradient card.
  final bool premium;

  /// How the day's calories divide across the four slots. Written out so the
  /// plan's number can be checked instead of trusted.
  List<String> get splitLines {
    const List<String> names = <String>['فطار', 'غدا', 'عشا', 'سناك'];
    const List<double> shares = <double>[0.30, 0.40, 0.25, 0.05];
    final List<String> lines = <String>[];
    int total = 0;
    for (int i = 0; i < names.length; i++) {
      final int part = (kcal * shares[i]).round();
      total += part;
      final int pct = (shares[i] * 100).round();
      lines.add('${names[i]} \u202A$pct% = $part\u202C سعرة');
    }
    lines.add('المجموع = $total سعرة في اليوم، موزعة على $days يوم.');
    return lines;
  }
}

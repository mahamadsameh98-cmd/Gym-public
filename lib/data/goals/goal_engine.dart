/// The goal engine: where a calorie target and its macros come from.
///
/// Every coefficient below is written down with the reason it was chosen,
/// because a member diets against these numbers. The rules:
///
/// - The basal rate is Mifflin-St Jeor from weight, height, age and sex.
/// - When a body-fat percentage is known (an InBody reading), Katch-McArdle
///   replaces it: it uses lean mass, which is what the body actually runs on,
///   so a scan upgrades the estimate instead of replacing the goal.
/// - Activity multiplies the basal rate.
/// - The goal is a share of that figure, and the pace is a rate in kilograms a
///   week, converted at 7700 kcal per kilogram of fat.
/// - Protein is grams per kilogram of lean mass when it is known, otherwise per
///   kilogram of body weight. Fat is a share of calories with a floor. Carbs are
///   the remainder, because they are the only one that should be.
/// - Floors and ceilings exist so a bad input cannot produce a target a member
///   could hurt himself with, and a capped target says it was capped.
///
/// Nothing here invents a sex or an age: a caller that does not know one asks.
library;

/// Which coefficients the basal rate uses.
enum GoalSex { male, female }

/// How active a normal day is. Four levels: 1.9 is an athlete's number and it
/// would hand most people a target they cannot eat to.
enum GoalActivity { sedentary, light, moderate, high }

/// What he wants to happen.
enum GoalKind { lose, build, hold }

/// How fast he wants it, in kilograms a week. Only used when losing.
enum GoalPace { slow, steady, fast }

extension GoalSexInfo on GoalSex {
  String get label => this == GoalSex.male ? 'راجل' : 'ست';
}

extension GoalActivityInfo on GoalActivity {
  String get label {
    switch (this) {
      case GoalActivity.sedentary:
        return 'مكتبي';
      case GoalActivity.light:
        return 'خفيف';
      case GoalActivity.moderate:
        return 'متوسط';
      case GoalActivity.high:
        return 'عمل بدني';
    }
  }

  /// The multiplier on the basal rate. These are the usual Mifflin factors.
  double get factor {
    switch (this) {
      case GoalActivity.sedentary:
        return 1.2;
      case GoalActivity.light:
        return 1.375;
      case GoalActivity.moderate:
        return 1.55;
      case GoalActivity.high:
        return 1.725;
    }
  }
}

extension GoalKindInfo on GoalKind {
  String get label {
    switch (this) {
      case GoalKind.lose:
        return 'أخس دهون';
      case GoalKind.build:
        return 'أبني عضل';
      case GoalKind.hold:
        return 'أفضل زي ما أنا';
    }
  }

  /// The share of maintenance the goal adds or takes. A percentage, not a flat
  /// number: 500 kcal off a 3500 kcal day is not the same diet as 500 off 1800.
  double get share {
    switch (this) {
      case GoalKind.lose:
        return -0.20;
      case GoalKind.build:
        return 0.10;
      case GoalKind.hold:
        return 0;
    }
  }
}

extension GoalPaceInfo on GoalPace {
  String get label {
    switch (this) {
      case GoalPace.slow:
        return 'هادي';
      case GoalPace.steady:
        return 'معتدل';
      case GoalPace.fast:
        return 'سريع';
    }
  }

  /// Kilograms a week, turned into a daily calorie delta at 7700 kcal per kg.
  double get kgPerWeek {
    switch (this) {
      case GoalPace.slow:
        return 0.25;
      case GoalPace.steady:
        return 0.5;
      case GoalPace.fast:
        return 0.75;
    }
  }

  int get dailyDelta => (kgPerWeek * 7700 / 7).round();
}

/// Everything the engine needs, and nothing it guesses.
class GoalInputs {
  const GoalInputs({
    required this.weightKg,
    required this.heightCm,
    required this.age,
    required this.sex,
    required this.activity,
    required this.goal,
    this.pace = GoalPace.steady,
    this.bodyFatPercent,
    this.targetKg,
  });

  final double weightKg;
  final double heightCm;
  final int age;
  final GoalSex sex;
  final GoalActivity activity;
  final GoalKind goal;
  final GoalPace pace;

  /// Known only when a scan was read. Null means the estimate is per kilogram
  /// of body weight instead of lean mass.
  final double? bodyFatPercent;

  /// The weight he is aiming at. It does not change the daily target: it is
  /// what the panel shows him next to where he is now.
  final double? targetKg;

  bool get hasLeanMass =>
      bodyFatPercent != null && bodyFatPercent! > 0 && bodyFatPercent! < 70;

  double get leanMassKg => hasLeanMass
      ? weightKg * (1 - bodyFatPercent! / 100)
      : weightKg;
}

/// What the engine answered, with the arithmetic still visible.
class GoalResult {
  const GoalResult({
    required this.bmr,
    required this.maintenance,
    required this.target,
    required this.proteinG,
    required this.fatG,
    required this.carbG,
    required this.capped,
    required this.formula,
    required this.usedLeanMass,
  });

  final int bmr;
  final int maintenance;
  final int target;
  final int proteinG;
  final int fatG;
  final int carbG;

  /// True when a floor or a ceiling moved the target, so the screen can say so
  /// instead of showing a number it did not honour.
  final bool capped;

  /// Which basal formula ran, so a stored result can be read years later.
  final String formula;

  /// Whether the protein figure came from lean mass rather than body weight.
  final bool usedLeanMass;

  /// The version of these coefficients. Stored with every result: changing a
  /// coefficient must not silently rewrite a member's existing target.
  static const String version = 'goals-v1';
}

/// The engine. Pure arithmetic, no I/O, so it can be tested and later moved to
/// the server without touching a screen.
GoalResult computeGoal(GoalInputs i) {
  final bool lean = i.hasLeanMass;

  // Mifflin-St Jeor: the default, and the one that needs a sex because it has
  // different constants for each.
  final double mifflin = 10 * i.weightKg +
      6.25 * i.heightCm -
      5 * i.age +
      (i.sex == GoalSex.male ? 5 : -161);

  // Katch-McArdle: 370 + 21.6 x lean mass. Preferred when a scan gives a body
  // fat percentage, because two people of the same weight with different lean
  // mass do not burn the same.
  final double katch = 370 + 21.6 * i.leanMassKg;

  final double bmr = lean ? katch : mifflin;
  final double maintenance = bmr * i.activity.factor;

  // The goal: a share of maintenance, and the pace decides the delta when he is
  // losing. The larger of the two applies, so "fast" means something.
  double delta;
  if (i.goal == GoalKind.hold) {
    delta = 0;
  } else if (i.goal == GoalKind.build) {
    delta = maintenance * GoalKind.build.share;
  } else {
    // Losing: the pace he picked is the delta. It is his rate, in kilograms a
    // week, not a percentage of somebody else's maintenance, and a slow pace
    // must stay slow even when 20% of his maintenance would be faster.
    delta = -i.pace.dailyDelta.toDouble();
  }

  final double raw = maintenance + delta;

  // Floors and ceilings. A man is not put under 1500 kcal, a woman not under
  // 1200, nothing goes above maintenance + 20% or above 4000.
  final double floor = i.sex == GoalSex.male ? 1500 : 1200;
  final double ceiling = (maintenance * 1.2) > 4000 ? 4000 : maintenance * 1.2;
  int target = raw.round();
  bool capped = false;
  if (target < floor) {
    target = floor.round();
    capped = true;
  } else if (target > ceiling) {
    target = ceiling.round();
    capped = true;
  }

  // Protein: 2.0 g per kg of lean mass when a scan knows it, 1.8 g per kg of
  // body weight when it does not, and never outside 1.6 to 2.4.
  // The range is applied to the same base the target came from: lean mass when
  // a scan knows it, body weight when it does not.
  final double proteinBase = lean ? i.leanMassKg : i.weightKg;
  final double proteinPerKg = lean ? 2.0 : 1.8;
  double protein = proteinBase * proteinPerKg;
  final double proteinFloor = proteinBase * 1.6;
  final double proteinCeiling = proteinBase * 2.4;
  if (protein < proteinFloor) {
    protein = proteinFloor;
  }
  if (protein > proteinCeiling) {
    protein = proteinCeiling;
  }
  // And never more than 35% of the day's calories.
  final double proteinCalories = protein * 4;
  if (proteinCalories > target * 0.35) {
    protein = (target * 0.35) / 4;
  }

  // Fat: 25% of calories, with a floor of 0.6 g per kilogram of body weight.
  double fat = (target * 0.25) / 9;
  final double fatFloor = i.weightKg * 0.6;
  if (fat < fatFloor) {
    fat = fatFloor;
  }

  // Carbohydrate is the remainder, and it cannot go negative: if protein and
  // fat together exceed the target, the target is the one that is wrong, so the
  // carbs read zero rather than a negative number.
  final double carbCalories = target - (protein * 4) - (fat * 9);
  final int carb = carbCalories <= 0 ? 0 : (carbCalories / 4).round();

  return GoalResult(
    bmr: bmr.round(),
    maintenance: maintenance.round(),
    target: target,
    proteinG: protein.round(),
    fatG: fat.round(),
    carbG: carb,
    capped: capped,
    formula: lean ? 'Katch-McArdle' : 'Mifflin-St Jeor',
    usedLeanMass: lean,
  );
}

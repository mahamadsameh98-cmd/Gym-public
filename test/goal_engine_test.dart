// The goal engine's arithmetic, pinned against numbers that can be checked by
// hand. His own InBody sheet is the first case: 73.4 kg, 165 cm, 25 years, male,
// 26.4% body fat, and the sheet's own basal rate is 1537 kcal.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/goals/goal_engine.dart';

const GoalInputs _his = GoalInputs(
  weightKg: 73.4,
  heightCm: 165,
  age: 25,
  sex: GoalSex.male,
  activity: GoalActivity.light,
  goal: GoalKind.lose,
  pace: GoalPace.steady,
  bodyFatPercent: 26.4,
);

void main() {
  test('a scan upgrades the basal rate to the sheet\'s own figure', () {
    final GoalResult r = computeGoal(_his);
    // Katch-McArdle on 54.02 kg of lean mass: 370 + 21.6 x 54.02 = 1537.
    expect(r.formula, 'Katch-McArdle');
    expect(r.bmr, 1537);
    expect(r.usedLeanMass, isTrue);
  });

  test('without a scan it is Mifflin-St Jeor, which needs the sex', () {
    const GoalInputs noScan = GoalInputs(
      weightKg: 73.4,
      heightCm: 165,
      age: 25,
      sex: GoalSex.male,
      activity: GoalActivity.light,
      goal: GoalKind.lose,
    );
    // 10 x 73.4 + 6.25 x 165 - 5 x 25 + 5 = 1645.
    expect(computeGoal(noScan).bmr, 1645);
    expect(computeGoal(noScan).formula, 'Mifflin-St Jeor');

    const GoalInputs woman = GoalInputs(
      weightKg: 73.4,
      heightCm: 165,
      age: 25,
      sex: GoalSex.female,
      activity: GoalActivity.light,
      goal: GoalKind.lose,
    );
    // The same body, 166 kcal lower: -161 instead of +5.
    expect(computeGoal(woman).bmr, 1645 - 166);
  });

  test('the goal is a share of maintenance and the pace is a rate', () {
    final GoalResult r = computeGoal(_his);
    // 1537 x 1.375 = 2113 maintenance, and the steady pace takes 550 a day.
    expect(r.maintenance, 2113);
    expect(r.target, 1563);

    // The fast pace takes more than the share does.
    final GoalResult fast = computeGoal(const GoalInputs(
      weightKg: 73.4,
      heightCm: 165,
      age: 25,
      sex: GoalSex.male,
      activity: GoalActivity.light,
      goal: GoalKind.lose,
      pace: GoalPace.fast,
      bodyFatPercent: 26.4,
    ));
    // 2113 - 825 = 1288, which is under the floor for a man, so it is capped
    // at 1500 and says so.
    expect(fast.target, 1500);
    expect(fast.capped, isTrue);
  });

  test('protein follows lean mass, fat has a floor, carbs are the remainder',
      () {
    final GoalResult r = computeGoal(_his);
    // 2.0 g per kg of 54.02 kg of lean mass = 108 g.
    expect(r.proteinG, 108);
    // 25% of 1563 kcal = 43 g, under the 44 g floor, so the floor applies.
    expect(r.fatG, 44);
    // What is left of the day: 1563 - 432 - 396 = 735 kcal of carbohydrate.
    expect(r.carbG, 184);
    // The macros add back up to the target, within rounding.
    final int total = r.proteinG * 4 + r.fatG * 9 + r.carbG * 4;
    expect((total - r.target).abs(), lessThanOrEqualTo(12));
  });

  test('a floor moves the target and says so', () {
    const GoalInputs tiny = GoalInputs(
      weightKg: 45,
      heightCm: 150,
      age: 60,
      sex: GoalSex.female,
      activity: GoalActivity.sedentary,
      goal: GoalKind.lose,
      pace: GoalPace.fast,
    );
    final GoalResult r = computeGoal(tiny);
    expect(r.target, greaterThanOrEqualTo(1200));
    expect(r.capped, isTrue);
  });

  test('a bad input cannot produce a dangerous number', () {
    const GoalInputs heavy = GoalInputs(
      weightKg: 200,
      heightCm: 190,
      age: 30,
      sex: GoalSex.male,
      activity: GoalActivity.high,
      goal: GoalKind.build,
    );
    final GoalResult r = computeGoal(heavy);
    expect(r.target, lessThanOrEqualTo(4000));
    // Protein never above 2.4 g per kg of body weight.
    expect(r.proteinG, lessThanOrEqualTo((200 * 2.4).round()));
    // Fat never under 0.6 g per kg.
    expect(r.fatG, greaterThanOrEqualTo((200 * 0.6).round()));
  });
}

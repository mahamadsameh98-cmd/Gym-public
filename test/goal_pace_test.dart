import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/goals/goal_engine.dart';

void main() {
  GoalInputs inputs(GoalPace pace) => GoalInputs(
        weightKg: 82,
        heightCm: 178,
        age: 27,
        sex: GoalSex.male,
        activity: GoalActivity.light,
        goal: GoalKind.lose,
        pace: pace,
      );

  test('the deficit is the pace he picked, not a bigger one', () {
    for (final GoalPace pace in GoalPace.values) {
      final GoalResult r = computeGoal(inputs(pace));
      expect(r.maintenance - r.target, pace.dailyDelta,
          reason: 'pace ${pace.name} should take ${pace.dailyDelta} a day');
    }
  });

  test('slow is a quarter of a kilo a week, and it stays that way', () {
    final GoalResult slow = computeGoal(inputs(GoalPace.slow));
    final GoalResult steady = computeGoal(inputs(GoalPace.steady));
    expect(slow.target, greaterThan(steady.target));
    expect(slow.target - steady.target, 275);
  });
}

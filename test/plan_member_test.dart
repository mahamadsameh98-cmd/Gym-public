import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/measurements.dart';
import 'package:gym_reach/models/nutrition_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One fact, one field: the calorie target lives on the member record, and
/// every screen asks that record. These tests hold that line.
void main() {
  // The plan is stored on the device, so these plain tests need the binding
  // and a set of mock preferences.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a plan belongs to the member it was asked for', () async {
    final MockApiClient api = MockApiClient();
    final WeeklyPlan kareem = await api.weeklyPlan('m-1');
    final WeeklyPlan me = await api.weeklyPlan('me');

    expect(kareem.memberId, 'm-1');
    expect(me.memberId, isNot('m-1'));
    expect(kareem.targetKcal, 2400, reason: 'كريم is on a 2400 bulk');
    expect(me.targetKcal, 1900);
  });

  test('the plan target is the member sheet target, not a constant', () async {
    final MockApiClient api = MockApiClient();
    final List<MemberSheet> sheets = await api.memberSheets();
    for (final MemberSheet sheet in sheets) {
      final WeeklyPlan plan = await api.weeklyPlan(sheet.id);
      expect(plan.targetKcal, sheet.targetKcal,
          reason: '${sheet.name} must read their own target');
      expect(sheet.planLabel, '${sheet.goal} ${sheet.targetKcal}');
    }
  });

  test('every day of the plan adds up to the plan target', () async {
    final MockApiClient api = MockApiClient();
    for (final String id in <String>['me', 'm-1', 'm-5']) {
      final WeeklyPlan plan = await api.weeklyPlan(id);
      for (final PlanDay day in plan.days) {
        final int sum =
            day.meals.fold<int>(0, (int a, PlanMeal m) => a + m.kcal);
        expect(sum, plan.targetKcal,
            reason: '${plan.memberId} ${day.label}: the day total is the '
                'target, or the screen prints two numbers that disagree');
      }
    }
  });

  test('the member screens and the plan read the same target', () async {
    final MockApiClient api = MockApiClient();
    final int target = (await api.weeklyPlan('me')).targetKcal;
    expect((await api.nutritionDay()).planTargetKcal, target);
    expect((await api.foodLog()).targetKcal, target);
  });

  test('saving a plan keeps it on the member it came from', () async {
    final MockApiClient api = MockApiClient();
    final WeeklyPlan plan = await api.weeklyPlan('m-5');
    final WeeklyPlan saved = await api.saveWeeklyPlan(plan);
    expect(saved.memberId, 'm-5');
    expect((await api.weeklyPlan('m-5')).targetKcal, plan.targetKcal);
  });
}

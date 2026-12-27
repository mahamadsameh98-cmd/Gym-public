import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/membership.dart';
import 'package:gym_reach/models/nutrition.dart';
import 'package:gym_reach/util/format.dart';

/// The date the member is promised must be a day he can use: a 30-day plan
/// starting on the 11th ends on the 9th of the next month, not the 10th.
void main() {
  test('the printed last day is start plus days minus one', () {
    final DateTime start = DateTime(2026, 12, 11);
    final DateTime storedEnd = start.add(const Duration(days: 30));
    expect(storedEnd, DateTime(2027, 1, 10));
    expect(lastUsableDay(storedEnd), DateTime(2027, 1, 9));

    final DateTime weekly = start.add(const Duration(days: 7));
    expect(lastUsableDay(weekly), DateTime(2026, 12, 17));
  });

  test('the card prints the last usable day, not the stored end', () {
    final Membership m = Membership(
      id: 'MS-1',
      memberId: 'GR-1',
      gymId: 'iron-house',
      planId: 'm',
      planName: 'شهري',
      status: MembershipStatus.active,
      startedAt: DateTime(2026, 12, 1),
      endsAt: DateTime(2026, 12, 31),
      visits: 4,
      paid: 2000,
    );
    expect(m.endLabel, '30 ديسمبر');
  });

  test('a running plan is the day target, and the macros follow it', () {
    const CalorieGoal own = CalorieGoal(maintenance: 2200, type: GoalType.cut);
    expect(own.target, 1700);

    const NutritionDay withPlan = NutritionDay(
      goal: own,
      planTargetKcal: 1900,
      planOwner: 'هبة',
      kcalEaten: 420,
      protein: 18,
      carbs: 62,
      fat: 9,
      meals: <MealEntry>[],
      // The plan owns the macros now, and these are its numbers, not a ratio
      // of the calories: a fixed split asked this member for 190 g of protein.
      macroProteinG: 112,
      macroCarbG: 170,
      macroFatG: 52,
    );
    expect(withPlan.kcalTarget, 1900);
    expect(withPlan.kcalLeft, 1480);
    expect(withPlan.macros.first.target, 112);
    expect(withPlan.hasMacroTargets, isTrue);

    const NutritionDay withoutPlan = NutritionDay(
      goal: own,
      kcalEaten: 420,
      protein: 18,
      carbs: 62,
      fat: 9,
      meals: <MealEntry>[],
    );
    expect(withoutPlan.kcalTarget, 1700);
    expect(withoutPlan.hasPlan, isFalse);
    // No plan and no engine result: no macro target to print, rather than a
    // ratio nobody chose.
    expect(withoutPlan.hasMacroTargets, isFalse);
  });

  test('every screen that prints a period prints the same last day', () {
    // The bookings row used the stored end while the confirmation and the
    // payment sheet used the last usable day: one subscription, two end days.
    final DateTime start = DateTime(2026, 11, 16);
    final DateTime storedEnd = DateTime(2026, 12, 16);
    expect(dateRange(start, lastUsableDay(storedEnd)), '16 نوفمبر - 15 ديسمبر');
    expect(fullDate(lastUsableDay(storedEnd)), '15 ديسمبر 2026');
  });

  test('a booking exposes only the last usable day to a screen', () {
    // The raw end is private to the model, so a screen cannot print it: this
    // is the door that four screens had walked through.
    final BookingDraft draft = BookingDraft(
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      branchId: 'iron-zamalek',
      branchName: 'الزمالك',
      planId: 'm',
      planName: 'شهري',
      planPeriod: 'شهر',
      startDate: DateTime(2026, 12, 11),
      endsAt: DateTime(2026, 12, 11).add(const Duration(days: 30)),
      amount: 2000,
    );
    expect(draft.endsOn, DateTime(2027, 1, 9));
  });
}

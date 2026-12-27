import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/reward_pass.dart';

void main() {
  test('gym terms choose optional time, admission or both', () {
    expect(const GymRewardTerms(pointCost: 25, admissions: 2).valid, isTrue);
    expect(
        const GymRewardTerms(
                pointCost: 25, days: 3, start: GymRewardStart.firstAdmission)
            .valid,
        isTrue);
    expect(
        const GymRewardTerms(
                pointCost: 25,
                days: 3,
                admissions: 2,
                start: GymRewardStart.redemption)
            .valid,
        isTrue);
    expect(const GymRewardTerms(pointCost: 25, days: 3).valid, isFalse);
    expect(const GymRewardTerms(pointCost: 25).valid, isFalse);
  });
  test('one use, bound to the issuing gym', () {
    final now = DateTime.utc(2026, 12, 12);
    const pass = RewardPass(
        id: 'local-test', gymId: 'gym-a', kind: RewardPassKind.singleClass);
    expect(pass.afterAdmission(gym: 'gym-b', serverTime: now), isNull);
    final used = pass.afterAdmission(gym: 'gym-a', serverTime: now)!;
    expect(used.admissionsLeft, 0);
    expect(used.afterAdmission(gym: 'gym-a', serverTime: now), isNull);
  });
  test('weekly ends on the earlier of seven uses or configured expiry', () {
    final now = DateTime.utc(2026, 12, 12);
    final expires = now.add(const Duration(days: 7));
    var pass = RewardPass(
        id: 'local-week',
        gymId: 'gym-a',
        kind: RewardPassKind.weekly,
        expiresAt: expires);
    expect(pass.afterAdmission(gym: 'gym-a', serverTime: expires), isNull);
    for (var i = 0; i < 7; i++) {
      expect(pass.admissionsLeft, 7 - i);
      pass = pass.afterAdmission(gym: 'gym-a', serverTime: now)!;
    }
    expect(pass.activeAt(now), isFalse);
    expect(
        const RewardPass(
                id: 'no-start-policy',
                gymId: 'gym-a',
                kind: RewardPassKind.weekly)
            .activeAt(now),
        isFalse);
  });

  test('gym reward ends at days, count, or the earlier of both', () {
    final t0 = DateTime.utc(2026, 12, 12, 9);
    const daysOnly = GymRewardTerms(
        pointCost: 100, days: 7, start: GymRewardStart.redemption);
    final daysPass = GymRewardPass(terms: daysOnly, redeemedAt: t0);
    expect(daysPass.expiresAt, t0.add(const Duration(days: 7)));
    expect(daysPass.admissionsLeft, isNull);
    expect(daysPass.activeAt(t0.add(const Duration(days: 7))), isFalse);

    const countOnly = GymRewardTerms(pointCost: 100, admissions: 2);
    var countPass = GymRewardPass(terms: countOnly, redeemedAt: t0);
    expect(countPass.expiresAt, isNull);
    countPass = countPass.afterAdmission(t0)!;
    expect(countPass.admissionsLeft, 1);
    countPass = countPass.afterAdmission(t0)!;
    expect(countPass.admissionsLeft, 0);
    expect(countPass.afterAdmission(t0), isNull);

    const both = GymRewardTerms(
        pointCost: 100,
        days: 3,
        admissions: 7,
        start: GymRewardStart.redemption);
    final bothPass = GymRewardPass(terms: both, redeemedAt: t0);
    expect(bothPass.activeAt(t0.add(const Duration(days: 3))), isFalse);
    expect(GymRewardPass(terms: both, redeemedAt: t0, used: 7).activeAt(t0),
        isFalse);
  });
  test('a first-admission start begins the clock exactly once', () {
    final t0 = DateTime.utc(2026, 12, 12, 9);
    const terms = GymRewardTerms(
        pointCost: 100, days: 7, start: GymRewardStart.firstAdmission);
    var pass = GymRewardPass(terms: terms, redeemedAt: t0);
    expect(pass.expiresAt, isNull);
    expect(pass.activeAt(t0.add(const Duration(days: 30))), isTrue);
    final first = t0.add(const Duration(days: 2));
    pass = pass.afterAdmission(first)!;
    expect(pass.expiresAt, first.add(const Duration(days: 7)));
    pass = pass.afterAdmission(first.add(const Duration(days: 1)))!;
    expect(pass.expiresAt, first.add(const Duration(days: 7)));
    expect(pass.activeAt(first.add(const Duration(days: 7))), isFalse);
  });
}

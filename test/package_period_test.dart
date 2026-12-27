// The package period is computed once and read everywhere. These are the rules
// it must never get wrong: the last day, a month that is 30 or 31 as the offer
// says, and an offer with no duration showing nothing rather than a guess.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/coach_session.dart';

CoachSessionOffer _offer({int? days}) => CoachSessionOffer(
      id: 's-pack',
      kind: SessionKind.pack,
      title: 'باقة',
      sessions: 4,
      price: 1000,
      durationDays: days,
    );

void main() {
  test('a 30-day package bought on the 1st runs through the 30th', () {
    final PackagePeriod p =
        PackagePeriod.of(_offer(days: 30), DateTime(2027, 1, 1))!;
    expect(p.start, DateTime(2027, 1, 1));
    expect(p.end, DateTime(2027, 1, 30));
    expect(p.isRunningOn(DateTime(2027, 1, 30)), isTrue);
    expect(p.isRunningOn(DateTime(2027, 1, 31)), isFalse);
    expect(p.daysLeftOn(DateTime(2027, 1, 30)), 1);
  });

  test('a 31-day package uses its own 31, not the calendar month', () {
    // February has 28 days: the period still runs 31 days from the start,
    // because the offer sold 31 and the calendar is not the offer's business.
    final PackagePeriod p =
        PackagePeriod.of(_offer(days: 31), DateTime(2027, 2, 1))!;
    expect(p.end, DateTime(2027, 3, 3));
  });

  test('a single session is not a package and has no period', () {
    expect(PackagePeriod.of(_offer(days: 1), DateTime(2027, 1, 1)), isNull);
  });

  test('an offer with no duration has no period at all', () {
    expect(PackagePeriod.of(_offer(), DateTime(2027, 1, 1)), isNull);
    expect(PackagePeriod.of(null, DateTime(2027, 1, 1)), isNull);
  });

  test('the day of booking is the first day, not day zero', () {
    final PackagePeriod p =
        PackagePeriod.of(_offer(days: 7), DateTime(2027, 5, 10))!;
    expect(p.daysLeftOn(DateTime(2027, 5, 10)), 7);
    expect(p.daysLeftOn(DateTime(2027, 5, 16)), 1);
    expect(p.daysLeftOn(DateTime(2027, 5, 20)), 0);
  });

  test('a booking made at night still starts on that day', () {
    final PackagePeriod p = PackagePeriod.of(
        _offer(days: 30), DateTime(2027, 1, 1, 23, 45))!;
    expect(p.start, DateTime(2027, 1, 1));
    expect(p.end, DateTime(2027, 1, 30));
  });
}

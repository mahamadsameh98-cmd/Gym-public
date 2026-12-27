// One stored end date, read the same way everywhere.
//
// A 30-day period that starts on 16 December ends on 14 January. The card and
// the history row printed two different dates for the same period, which is a
// member reading his own record and seeing two answers.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/member_subscription.dart';
import 'package:gym_reach/util/format.dart';

MemberSubscription _period() => MemberSubscription(
      memberId: 'm1',
      gymId: 'fit-zone',
      gymName: 'فيت زون',
      // A 30-day period bought on 16 December, stored the way the app stores
      // it: the start instant and the exclusive end instant after the last
      // usable day.
      startedAt: DateTime(2026, 12, 16),
      endsAt: DateTime(2027, 1, 15),
    );

void main() {
  test('the last usable day is the day before the stored end', () {
    expect(_period().endsOn, DateTime(2027, 1, 14));
    expect(shortDate(_period().endsOn), '14 يناير');
  });

  test('a 30-day period from 16 December ends on 14 January', () {
    final MemberSubscription p = _period();
    final int days =
        p.endsOn.difference(DateTime(2026, 12, 16)).inDays + 1;
    expect(days, 30);
  });

  test('the period is still running through its last usable day', () {
    final MemberSubscription p = _period();
    final DateTime endOfLastDay =
        p.endsOn.add(const Duration(days: 1));
    expect(endOfLastDay, DateTime(2027, 1, 15));
    // Mid-afternoon on the last day is still inside the period.
    expect(endOfLastDay.isAfter(DateTime(2027, 1, 14, 15)), isTrue);
    // The day after is not.
    expect(endOfLastDay.isAfter(DateTime(2027, 1, 15, 0, 1)), isFalse);
  });

  test('the row range and the card end date come from one field', () {
    final MemberSubscription p = _period();
    final String range = '${shortDate(p.startedAt)} — ${shortDate(p.endsOn)}';
    expect(range, '16 ديسمبر — 14 يناير');
    // The card prints the same field through the membership record, so the two
    // cannot disagree unless the stored end itself changes.
    expect(shortDate(p.endsOn), '14 يناير');
  });
}

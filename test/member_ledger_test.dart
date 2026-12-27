// The ledger's documents: what the app writes is what the rules and the
// database read, and what comes back is the same record. These are pure data
// checks; the rules themselves are proved against the emulator by
// tool/firestore_rules_test.py.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/member_ledger_repository.dart';

void main() {
  test('a membership survives the trip through the database', () {
    final MembershipRecord before = MembershipRecord(
      memberId: 'uid-1',
      gymId: 'other-owned-gym',
      gymName: 'جيم حد تاني',
      planName: 'شهري',
      status: 'شغال',
      startedAt: DateTime.utc(2026, 12, 17),
      endsAt: DateTime.utc(2027, 1, 17),
      priceEgp: 2000,
    );

    final MembershipRecord? after =
        MembershipRecord.fromMap(before.toMap());

    expect(after, isNotNull);
    expect(after!.memberId, 'uid-1');
    expect(after.gymId, 'other-owned-gym');
    expect(after.gymName, 'جيم حد تاني');
    expect(after.status, 'شغال');
    expect(after.priceEgp, 2000);
    expect(after.endsAt, DateTime.utc(2027, 1, 17));
  });

  test('a membership with no member or no gym is not a membership', () {
    expect(MembershipRecord.fromMap(<String, dynamic>{'gymId': 'g'}), isNull);
    expect(MembershipRecord.fromMap(<String, dynamic>{'memberId': 'm'}), isNull);
  });

  test('a visit keeps the minutes and the day it happened', () {
    final VisitRecord visit = VisitRecord(
      id: 'v1',
      memberId: 'uid-1',
      gymId: 'other-owned-gym',
      at: DateTime.utc(2026, 12, 17, 9, 30),
      minutes: 55,
    );
    final VisitRecord? back = VisitRecord.fromMap('v1', visit.toMap());
    expect(back!.minutes, 55);
    expect(back.at, DateTime.utc(2026, 12, 17, 9, 30));
    expect(back.memberId, 'uid-1');
  });

  test('a booking carries the slot the member reads', () {
    final BookingRecord booking = BookingRecord(
      id: 'b1',
      memberId: 'uid-1',
      gymId: 'other-owned-gym',
      slot: 'السبت 19 ديسمبر · 6:00 م',
      status: 'محجوز',
      at: DateTime.utc(2026, 12, 17, 10),
    );
    final BookingRecord? back = BookingRecord.fromMap('b1', booking.toMap());
    expect(back!.slot, 'السبت 19 ديسمبر · 6:00 م');
    expect(back.status, 'محجوز');
  });
}

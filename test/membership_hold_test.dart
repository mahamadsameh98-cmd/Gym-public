import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/membership.dart';

/// The pause rule: a pause freezes what is left and gives back exactly that,
/// counted from the moment of the resume. No cycle may add a day, however it is
/// ordered or repeated.
Membership membershipWith({
  required DateTime endsAt,
  MembershipHold? hold,
}) {
  return Membership(
    id: 'MS-1',
    memberId: 'm-1',
    gymId: 'iron-house',
    planId: 'm',
    planName: 'شهري',
    status: hold == null ? MembershipStatus.active : MembershipStatus.frozen,
    startedAt: endsAt.subtract(const Duration(days: 30)),
    endsAt: endsAt,
    visits: 3,
    paid: 2000,
    hold: hold,
  );
}

/// What the member sees left, from [now].
int leftAt(Membership m, DateTime now) {
  return m.daysLeftAt(now);
}

/// The end date a resume produces: the frozen figure counted from the resume.
DateTime endAfterResume(Membership m, DateTime now) {
  final MembershipHold? h = m.hold;
  final int left = h == null ? leftAt(m, now) : h.remainingAt(now);
  return now.add(Duration(days: left));
}

void main() {
  final DateTime start = DateTime(2026, 12, 11, 9);

  test('20 days, pause 7, resume the same day, still 20', () {
    final DateTime endsAt = start.add(const Duration(days: 20));
    final Membership before = membershipWith(endsAt: endsAt);
    expect(leftAt(before, start), 20);

    // Paused at 9am for 7 days.
    final Membership paused = membershipWith(
      endsAt: endsAt,
      hold: MembershipHold(
        frozenAt: start,
        remainingDays: leftAt(before, start),
        days: 7,
      ),
    );

    // Still frozen the same evening.
    final DateTime sameDay = start.add(const Duration(hours: 8));
    expect(leftAt(paused, sameDay), 20);

    // Resumed the same day: the end date moves out to now + 20, so the member
    // keeps the 20 days she paid for and gains nothing.
    final DateTime endsAfter = endAfterResume(paused, sameDay);
    final Membership resumed = membershipWith(endsAt: endsAfter);
    expect(leftAt(resumed, sameDay), 20);
  });

  test('a pause left running longer than it was set for does not bank days',
      () {
    final DateTime endsAt = start.add(const Duration(days: 20));
    final Membership paused = membershipWith(
      endsAt: endsAt,
      hold: MembershipHold(
        frozenAt: start,
        remainingDays: 20,
        days: 7,
      ),
    );

    // Day 3 of a 7-day pause: still 20 left.
    expect(leftAt(paused, start.add(const Duration(days: 3))), 20);

    // Day 10: the pause was only good for 7, so 3 days have been counting.
    expect(leftAt(paused, start.add(const Duration(days: 10))), 17);

    // Resuming on day 10 gives 17 from that moment, not 20.
    final DateTime day10 = start.add(const Duration(days: 10));
    final Membership resumed =
        membershipWith(endsAt: endAfterResume(paused, day10));
    expect(leftAt(resumed, day10), 17);
    expect(leftAt(resumed, day10.add(const Duration(days: 4))), 13);
  });

  test('three pause and resume cycles on the same day add nothing', () {
    DateTime endsAt = start.add(const Duration(days: 20));
    DateTime now = start;
    for (int i = 0; i < 3; i++) {
      final Membership current = membershipWith(endsAt: endsAt);
      expect(leftAt(current, now), 20);
      final Membership paused = membershipWith(
        endsAt: endsAt,
        hold: MembershipHold(
          frozenAt: now,
          remainingDays: leftAt(current, now),
          days: 7,
        ),
      );
      endsAt = endAfterResume(paused, now);
      now = now.add(const Duration(hours: 2));
    }
    expect(leftAt(membershipWith(endsAt: endsAt), now), 20);
  });

  test('a pause does not shorten the membership either', () {
    final DateTime endsAt = start.add(const Duration(days: 20));
    final Membership paused = membershipWith(
      endsAt: endsAt,
      hold: MembershipHold(frozenAt: start, remainingDays: 20, days: 30),
    );
    // A month-long pause, resumed after 20 days: still 20 days to use.
    expect(leftAt(paused, start.add(const Duration(days: 20))), 20);
  });

  test('the card reads the frozen figure while paused', () {
    // Relative to now, not to a fixed date: the pause has to still be running
    // for this to test the frozen figure, and a fixed frozenAt in the past
    // meant the test went red on its own once the calendar caught up with it
    // — a red that says nothing about the code and stops the build.
    final DateTime now = DateTime.now();
    final Membership paused = membershipWith(
      endsAt: now.add(const Duration(days: 20)),
      hold: MembershipHold(
        frozenAt: now.subtract(const Duration(days: 1)),
        remainingDays: 20,
        days: 7,
      ),
    );
    expect(paused.frozen, isTrue);
    expect(paused.daysLeft, 20);
  });
}

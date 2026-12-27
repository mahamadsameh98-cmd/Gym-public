// The id a bought period is filed under.
//
// The document id is what makes a double tap or a retry after a dropped
// connection update one purchase instead of buying it twice, so it has to be
// derived from the period itself and be stable across runs and timezones.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/firestore_subscription_store.dart';
import 'package:gym_reach/models/member_subscription.dart';

MemberSubscription _row({DateTime? startedAt, String gymId = 'iron-house'}) =>
    MemberSubscription(
      memberId: 'm-1',
      gymId: gymId,
      gymName: 'أيرون هاوس',
      startedAt: startedAt ?? DateTime.utc(2026, 12, 17, 9, 30),
      endsAt: (startedAt ?? DateTime.utc(2026, 12, 17, 9, 30))
          .add(const Duration(days: 30)),
    );

void main() {
  test('the same period always gets the same id', () {
    expect(FirestoreSubscriptionStore.periodIdFor(_row()),
        FirestoreSubscriptionStore.periodIdFor(_row()));
  });

  test('the time of day does not make a second purchase', () {
    final MemberSubscription morning = _row();
    final MemberSubscription evening = _row(
      startedAt: DateTime.utc(2026, 12, 17, 21, 5),
    );
    expect(FirestoreSubscriptionStore.periodIdFor(morning),
        FirestoreSubscriptionStore.periodIdFor(evening));
  });

  test('a different day or a different gym is a different purchase', () {
    final String base = FirestoreSubscriptionStore.periodIdFor(_row());
    final String nextDay = FirestoreSubscriptionStore.periodIdFor(
      _row(startedAt: DateTime.utc(2027, 1, 17, 9, 30)),
    );
    final String otherGym =
        FirestoreSubscriptionStore.periodIdFor(_row(gymId: 'elite-gym'));
    expect(nextDay, isNot(base));
    expect(otherGym, isNot(base));
    expect(base, contains('iron-house'));
    expect(base, contains('2026-12-17'));
  });
}

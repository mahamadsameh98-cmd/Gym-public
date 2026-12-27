// Ending a subscription is its own act, with its own words.
//
// The bug this guards: a paid monthly membership sat in حجوزاتي with a
// "إلغاء الحجز" action, which promises cancelling a session, not ending a
// subscription.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/membership.dart';

void main() {
  test('ending a membership leaves no days on it', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final Membership before = (await api.membership('m-1'))!;
    expect(before.daysLeft, greaterThan(0));

    final Membership after = await api.endMembership(membershipId: before.id);
    expect(after.daysLeft, 0);
    expect(after.frozen, isFalse);

    final Membership reread = (await api.membership('m-1'))!;
    expect(reread.daysLeft, 0);
  });

  test('ending a frozen membership clears the hold', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final Membership before = (await api.membership('m-1'))!;
    await api.holdMembership(
      membershipId: before.id,
      start: DateTime.now(),
      days: 14,
    );
    final Membership after = await api.endMembership(membershipId: before.id);
    expect(after.frozen, isFalse);
    expect(after.daysLeft, 0);
  });
}

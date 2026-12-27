// One member record per account.
//
// The bug this guards: the mock held a single member, so signing up with a new
// address changed the gym and the name under the other account. Two accounts
// must never share a profile.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/member_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/member.dart';

void main() {
  test('each account gets its own record', () async {
    final MemoryMemberStore store = MemoryMemberStore();
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      memberStore: store,
    );

    await api.setActiveAccount('owner@example.com', name: 'محمد سامح');
    final Member owner = await api.currentMember();
    // The name he signed up with, not the email prefix.
    expect(owner.name, 'محمد سامح');
    await api.setHomeGym(memberId: owner.id, gymId: 'iron-house');

    await api.setActiveAccount('new@example.com');
    final Member fresh = await api.currentMember();

    expect(fresh.homeGymId, isEmpty);
    expect(fresh.id, isNot(owner.id));

    // The first account's record is untouched by the second one.
    await api.setActiveAccount('owner@example.com');
    final Member back = await api.currentMember();
    expect(back.homeGymId, 'iron-house');
  });
}

// A member who has not chosen a gym is a real state, not a silent default.
//
// Before this, a new account kept whatever gym was seeded, so the picker's
// whole point was undone the moment someone backed out of it.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/member.dart';

void main() {
  test('a member can hold no gym, and then hold one again', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final Member before = await api.currentMember();
    expect(before.homeGymId, isNotEmpty);

    final Member cleared = await api.clearHomeGym(memberId: before.id);
    expect(cleared.homeGymId, isEmpty);

    final Member chosen = await api.setHomeGym(
      memberId: before.id,
      gymId: 'iron-house',
    );
    expect(chosen.homeGymId, 'iron-house');
  });
}

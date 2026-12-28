// The name the app greets a member with.
//
// The bug this guards: a member record could be made before his name was
// known, and it then carried the first part of his address as his name for
// good. He signed up with his name and the app called him member.example.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/member.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a record made without a name takes the name the account knows',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    // What a session that arrived before the name was set leaves behind.
    await api.setActiveAccount('member@example.com');
    expect((await api.currentMember()).name, 'member.example');

    // The next sign-in knows the name he typed at sign-up.
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final Member healed = await api.currentMember();
    expect(healed.name, 'محمد');
  });

  test('a name he chose himself is never overwritten', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('someone@gymreach.test', name: 'محمد');
    await api.updateProfile(name: 'محمد سامي');

    await api.setActiveAccount('someone@gymreach.test', name: 'محمد');
    expect((await api.currentMember()).name, 'محمد سامي');
  });
}

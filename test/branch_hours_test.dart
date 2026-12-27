// Item 11: a branch's opening hours, men's and women's, and what the member's
// gym page reads back.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/branch_hours_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/branch_hours.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<MockApiClient> openHours() async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'hours', enabled: true);
    return api;
  }

  test('the gym writes both windows and the member page shows them', () async {
    final MockApiClient api = await openHours();
    final BranchHours saved = await api.setBranchHours(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      menOpen: 360,
      menClose: 1380,
      womenOpen: 780,
      womenClose: 1020,
    );
    expect(saved.menLabel, '6 ص - 11 م');
    expect(saved.womenLabel, '1 م - 5 م');
    expect(saved.hasWomen, isTrue);

    final GymProfile profile = await api.gymProfile('iron-house');
    final GymBranch branch =
        profile.branches.firstWhere((GymBranch b) => b.id == 'iron-zamalek');
    expect(branch.opensAt, '6 ص');
    expect(branch.closesAt, '11 م');
    expect(branch.womenHours, '1 م - 5 م');
    // A branch the gym did not touch keeps its listed hours.
    final GymBranch other =
        profile.branches.firstWhere((GymBranch b) => b.id != 'iron-zamalek');
    expect(other.womenHours, '');
  });

  test('a branch can run a men\'s window only', () async {
    final MockApiClient api = await openHours();
    final BranchHours saved = await api.setBranchHours(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      menOpen: 480,
      menClose: 1320,
    );
    expect(saved.hasWomen, isFalse);
    expect(saved.womenLabel, '');
    final GymProfile profile = await api.gymProfile('iron-house');
    final GymBranch branch =
        profile.branches.firstWhere((GymBranch b) => b.id == 'iron-zamalek');
    expect(branch.womenHours, '');
  });

  test('with the opening-hours capability closed the gym cannot write hours',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'hours', enabled: false);
    await expectLater(
      api.setBranchHours(
          gymId: 'iron-house',
          branchId: 'iron-zamalek',
          menOpen: 360,
          menClose: 1380),
      throwsA(isA<ProfileFailure>()),
    );
    final GymProfile profile = await api.gymProfile('iron-house');
    final GymBranch branch =
        profile.branches.firstWhere((GymBranch b) => b.id == 'iron-zamalek');
    expect(branch.opensAt, '6 ص');
  });

  test('half a women\'s window is refused rather than guessed', () async {
    final MockApiClient api = await openHours();
    await expectLater(
      api.setBranchHours(
          gymId: 'iron-house',
          branchId: 'iron-zamalek',
          menOpen: 360,
          menClose: 1380,
          womenOpen: 780),
      throwsA(isA<ProfileFailure>()),
    );
  });

  test('a window that opens and closes at the same minute is refused',
      () async {
    final MockApiClient api = await openHours();
    await expectLater(
      api.setBranchHours(
          gymId: 'iron-house',
          branchId: 'iron-zamalek',
          menOpen: 600,
          menClose: 600),
      throwsA(isA<ProfileFailure>()),
    );
  });

  test('hours written in one session are what the next session reads',
      () async {
    await BranchHoursStore().write(
      'iron-house',
      const BranchHours(
          branchId: 'iron-zamalek',
          menOpen: 420,
          menClose: 1290,
          womenOpen: 900,
          womenClose: 1080),
    );
    final MockApiClient later = MockApiClient(latency: Duration.zero);
    final List<BranchHours> rows = await later.branchHours('iron-house');
    expect(rows.single.menLabel, '7 ص - 9:30 م');
    expect(rows.single.womenLabel, '3 م - 6 م');
  });
}

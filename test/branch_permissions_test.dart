// Item 7, data layer: a branch's effective permission is the gym's grant AND
// the branch's, and closing a branch is its own state.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/community_group.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<MockApiClient> gymWith({
    required bool prices,
    required bool branches,
  }) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: prices);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'branches', enabled: branches);
    return api;
  }

  test('gym on, branch on: the branch has it', () async {
    final MockApiClient api = await gymWith(prices: true, branches: true);
    await api.setBranchGrant(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        grant: 'prices',
        enabled: true);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-zamalek', grant: 'prices'),
        isTrue);
  });

  test('gym on, branch off: the branch does not have it', () async {
    final MockApiClient api = await gymWith(prices: true, branches: true);
    await api.setBranchGrant(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        grant: 'prices',
        enabled: false);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-zamalek', grant: 'prices'),
        isFalse);
  });

  test('gym off, branch on: the branch still does not have it', () async {
    final MockApiClient api = await gymWith(prices: false, branches: true);
    await api.setBranchGrant(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        grant: 'prices',
        enabled: true);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-zamalek', grant: 'prices'),
        isFalse);
  });

  test('a branch that was never narrowed inherits the gym\'s grant', () async {
    final MockApiClient api = await gymWith(prices: true, branches: true);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-maadi', grant: 'prices'),
        isTrue);
  });

  test('one branch narrowed leaves the other alone', () async {
    final MockApiClient api = await gymWith(prices: true, branches: true);
    await api.setBranchGrant(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        grant: 'prices',
        enabled: false);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-zamalek', grant: 'prices'),
        isFalse);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-maadi', grant: 'prices'),
        isTrue);
  });

  test('closing a branch is a separate state from closing a capability',
      () async {
    final MockApiClient api = await gymWith(prices: true, branches: true);
    // Narrow prices at the branch, then close the branch itself.
    await api.setBranchGrant(
        gymId: 'iron-house',
        branchId: 'iron-zamalek',
        grant: 'prices',
        enabled: false);
    // The owner's powers come from the device record, not from the address.
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setBranchOpen(
        gymId: 'iron-house', branchId: 'iron-zamalek', open: false);
    // The owner's page shows the branch closed, and a member cannot book there.
    final ProviderDetail closed = await api.providerDetail('p-iron');
    final BranchStatus branch =
        closed.branches.firstWhere((BranchStatus b) => b.id == 'iron-zamalek');
    expect(branch.open, isFalse);
    await expectLater(
      api.createBooking(
        BookingRequest(
          gymId: 'iron-house',
          branchId: 'iron-zamalek',
          planId: 'm',
          startDate: DateTime.now(),
          paymentMethod: PaymentMethod.atGym,
        ),
      ),
      throwsA(isA<GroupNotice>()),
    );
    // The capability narrowing is still recorded on its own.
    final Map<String, Map<String, bool>> grants =
        await api.branchGrants('iron-house');
    expect(grants['iron-zamalek']!['prices'], isFalse);
    // Opening the branch again does not undo the narrowing.
    // The owner's powers come from the device record, not from the address.
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setBranchOpen(
        gymId: 'iron-house', branchId: 'iron-zamalek', open: true);
    final ProviderDetail open = await api.providerDetail('p-iron');
    expect(
        open.branches
            .firstWhere((BranchStatus b) => b.id == 'iron-zamalek')
            .open,
        isTrue);
    expect(
        await api.branchCapability(
            gymId: 'iron-house', branchId: 'iron-zamalek', grant: 'prices'),
        isFalse);
  });

  test('with the branches capability closed the gym cannot set branch grants',
      () async {
    final MockApiClient api = await gymWith(prices: true, branches: false);
    await expectLater(
      api.setBranchGrant(
          gymId: 'iron-house',
          branchId: 'iron-zamalek',
          grant: 'prices',
          enabled: false),
      throwsA(isA<ProfileFailure>()),
    );
  });
}

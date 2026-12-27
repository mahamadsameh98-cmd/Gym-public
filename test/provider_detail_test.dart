// The owner opens a provider, reads their record, and the switches he flips
// actually reach that provider's own screens.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
/// The admin operations ask the owner record. A test that reviews, suspends or
/// invites is the owner doing it, so it records the owner first; the applicant
/// account it switches back to stays an ordinary account.
const String _ownerAddress = 'member@example.com';

Future<void> _asOwner(MockApiClient api) async {
  await OwnerRecord().set(_ownerAddress);
  await api.setActiveAccount(_ownerAddress, name: 'محمد');
}


void main() {
  test('a provider page carries the record the list never showed', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    final ProviderDetail detail = await api.providerDetail('p-iron');
    expect(detail.provider.name, 'أيرون هاوس');
    expect(detail.provider.email, isNotEmpty);
    expect(detail.provider.since, isNotNull);
    expect(detail.provider.subscription, isNotEmpty);
    // A gym page carries its branches with what stands on each.
    expect(detail.branches, isNotEmpty);
    expect(
        detail.branches.every((BranchStatus b) => b.name.isNotEmpty), isTrue);
  });

  test('each role has its own grants, and supplements is one of them',
      () async {
    final Set<String> gym =
        grantsFor(ProviderKind.gym).map((ProviderGrant g) => g.key).toSet();
    final Set<String> coach =
        grantsFor(ProviderKind.coach).map((ProviderGrant g) => g.key).toSet();
    final Set<String> supplements = grantsFor(ProviderKind.supplements)
        .map((ProviderGrant g) => g.key)
        .toSet();
    expect(gym.contains('offers'), isTrue);
    expect(coach.contains('sessions'), isTrue);
    // No store, so no products switch and no orders switch to grant.
    expect(supplements.contains('catalog'), isFalse);
    expect(supplements.contains('orders'), isFalse);
    expect(supplements.contains('offers'), isTrue);
    // A coach gets the shared set (photo, offers, prices, duration) and not a
    // gym's own switches.
    expect(coach.contains('offers'), isTrue);
    expect(coach.contains('branches'), isFalse);
  });

  test('a supplements provider has its own row and its own grants', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _asOwner(api);
    final AdminDashboard d = await api.adminDashboard();
    final ManagedProvider vita = d.providers
        .firstWhere((ManagedProvider p) => p.kind == ProviderKind.supplements);
    expect(vita.name, isNotEmpty);
    expect(vita.email, isNotEmpty);
    expect(vita.grantOn('catalog'), isFalse);
    expect(vita.grantOn('orders'), isFalse);
    expect(vita.grantOn('offers'), isTrue);
    // No branches: it is not a gym.
    final ProviderDetail detail = await api.providerDetail(vita.id);
    expect(detail.branches, isEmpty);
  });

  test('the owner switch reaches the gym dashboard', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    expect((await api.gymDashboard('iron-house')).offersEnabled, isTrue);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'offers', enabled: false);
    expect((await api.gymDashboard('iron-house')).offersEnabled, isFalse,
        reason: 'the gym must see the owner switch, not its own opinion');
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'offers', enabled: true);
    expect((await api.gymDashboard('iron-house')).offersEnabled, isTrue);
  });

  test('closing a branch keeps its record and reports what stands on it',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final ProviderDetail before = await api.providerDetail('p-iron');
    final BranchStatus first = before.branches.first;
    expect(first.open, isTrue);

    await OwnerRecord().set('member@example.com');

    await api.setActiveAccount('member@example.com');
    await api.setBranchOpen(gymId: 'p-iron', branchId: first.id, open: false);

    final ProviderDetail after = await api.providerDetail('p-iron');
    final BranchStatus closed =
        after.branches.firstWhere((BranchStatus b) => b.id == first.id);
    expect(closed.open, isFalse);
    // The branch is still there, with its counts: closing is not deleting.
    expect(after.branches.length, before.branches.length);
    expect(closed.name, first.name);
  });

  test('the switches and the branch state survive a restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'offers', enabled: false);
    final ProviderDetail before = await api.providerDetail('p-iron');
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setBranchOpen(
        gymId: 'p-iron', branchId: before.branches.first.id, open: false);

    // A new client on the same device: the owner's switches are still his.
    final MockApiClient reopened = MockApiClient(latency: Duration.zero);
    final ProviderDetail detail = await reopened.providerDetail('p-iron');
    expect(detail.provider.grantOn('offers'), isFalse);
    expect(
        detail.branches
            .firstWhere((BranchStatus b) => b.id == before.branches.first.id)
            .open,
        isFalse);
    // And the gym's own screen still obeys after the restart.
    expect((await reopened.gymDashboard('iron-house')).offersEnabled, isFalse);
  });
}

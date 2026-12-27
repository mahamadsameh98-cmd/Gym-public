// The owner closes one branch. That branch leaves what members can search and
// subscribe to, and the gym itself stays open and bookable at its other branch.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

void main() {
  test('a closed branch leaves the member view, the gym does not', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    final GymProfile before = await api.gymProfile('iron-house');
    expect(before.branches.length, greaterThan(1));
    final String closed = before.branches.first.id;
    final String kept = before.branches.last.id;

    await OwnerRecord().set('member@example.com');

    await api.setActiveAccount('member@example.com');
    await api.setBranchOpen(
        gymId: 'iron-house', branchId: closed, open: false);

    // Members no longer see the closed branch.
    final GymProfile after = await api.gymProfile('iron-house');
    expect(after.branches.any((GymBranch b) => b.id == closed), isFalse);
    expect(after.branches.any((GymBranch b) => b.id == kept), isTrue);

    // The gym itself is still there and still subscribable at its other branch.
    final List<Gym> gyms = await api.gyms();
    expect(gyms.any((Gym g) => g.id == 'iron-house'), isTrue);
    final Booking booking = await api.createBooking(BookingRequest(
      gymId: 'iron-house',
      branchId: kept,
      planId: 'm',
      startDate: DateTime.now(),
      paymentMethod: PaymentMethod.atGym,
    ));
    expect(booking.branchId, kept);

    // The owner still sees the closed branch and can reopen it.
    final ProviderDetail detail = await api.providerDetail('p-iron');
    final BranchStatus closedStatus = detail.branches
        .firstWhere((BranchStatus b) => b.name == before.branches.first.name);
    expect(closedStatus.open, isFalse);
  });

  test('booking the closed branch is refused', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final GymProfile before = await api.gymProfile('iron-house');
    final String closed = before.branches.first.id;
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setBranchOpen(
        gymId: 'iron-house', branchId: closed, open: false);

    await expectLater(
      api.createBooking(BookingRequest(
        gymId: 'iron-house',
        branchId: closed,
        planId: 'm',
        startDate: DateTime.now(),
        paymentMethod: PaymentMethod.atGym,
      )),
      throwsA(anything),
    );
  });
}

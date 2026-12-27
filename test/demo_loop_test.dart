import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/dashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('one gym on both sides: reception finds the member who just joined it',
      () async {
    final api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('demo@example.com', name: 'عضو تجريبي');
    await api.updateProfile(phone: '01000000000');
    final me = await api.currentMember();
    await api.setHomeGym(memberId: me.id, gymId: 'iron-house');

    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    await api.createBooking(BookingRequest(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      planId: 'm',
      startDate: day,
      paymentMethod: PaymentMethod.atGym,
    ));

    final List<DoorMember> found =
        await api.findDoorMembers('iron-house', '0100');
    expect(found, isNotEmpty);
    expect(found.first.name, 'عضو تجريبي');

    final List<DoorMember> other = await api.findDoorMembers('gym-24', '0100');
    expect(other, isEmpty);
  });
}

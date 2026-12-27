import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('phone check-in is gym-scoped, rejects expired and duplicates',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('door@example.com', name: 'نهى');
    await api.updateProfile(phone: '01001234876');
    Future<Booking> bookingAt(DateTime time) =>
        api.createBooking(BookingRequest(
            gymId: 'iron-house',
            branchId: 'iron-zamalek',
            planId: 'd',
            startDate: time,
            paymentMethod: PaymentMethod.atGym));
    final expired =
        await bookingAt(DateTime.now().subtract(const Duration(days: 60)));
    expect((await api.findDoorMembers('iron-house', '٤٨٧٦')).single.status,
        'الاشتراك منتهي');
    await expectLater(api.receptionCheckIn('iron-house', expired.id),
        throwsA(isA<ProfileFailure>()));
    expect(await api.findDoorMembers('body-lab', '4876'), isEmpty);
    final active = await bookingAt(DateTime.now());
    expect((await api.findDoorMembers('iron-house', '4876')).single.bookingId,
        active.id);
    await api.receptionCheckIn('iron-house', active.id);
    expect((await api.findDoorMembers('iron-house', '4876')).single.status,
        'الدخول متسجل النهاردة');
    await expectLater(api.receptionCheckIn('iron-house', active.id),
        throwsA(isA<ProfileFailure>()));
    final today = await api.gymDashboard('iron-house');
    expect(today.checkInsToday, 1);
    expect(today.today.single.checkedIn, isTrue);
  });
}

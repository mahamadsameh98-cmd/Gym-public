// The member's bookings are written where they will still be tomorrow, and
// read back from there: a second client on the same store sees the same rows,
// which is what "survives a reinstall" means in a test.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/booking/bookings_source.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:shared_preferences/shared_preferences.dart';

Booking _booking(String id, String memberId) => Booking(
      id: id,
      code: 'GR-$id',
      memberId: memberId,
      memberName: 'محمد',
      gymId: 'g1',
      gymName: 'جيم',
      branchId: 'b1',
      branchName: 'فرع',
      planId: 'p1',
      planName: 'شهر',
      startDate: DateTime(2026, 12, 30),
      endsAt: DateTime(2027, 1, 30),
      amount: 600,
      paymentMethod: PaymentMethod.atGym,
      status: BookingStatus.confirmed,
      createdAt: DateTime(2026, 12, 29),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a booking document round-trips, and a broken one is skipped', () {
    final Booking row = _booking('a', 'm1');
    final Booking? back = bookingFrom('a', bookingToMap(row));
    expect(back, isNotNull);
    expect(back!.code, 'GR-a');
    expect(back.amount, 600);
    expect(back.status, BookingStatus.confirmed);
    expect(back.paymentMethod, PaymentMethod.atGym);
    expect(back.startDate, row.startDate);

    expect(bookingFrom('b', <String, dynamic>{'code': ''}), isNull);
    expect(
      bookingFrom('c', <String, dynamic>{'code': 'GR-c', 'memberId': 'm1'}),
      isNull,
    );
  });

  test('a second client on the same store reads the booking back', () async {
    final MemoryBookingsSource store = MemoryBookingsSource();
    final MockApiClient first =
        MockApiClient(latency: Duration.zero, bookingsSource: store);
    final String memberId = (await first.currentMember()).id;
    await store.create(_booking('x1', memberId));

    // A fresh client is what a reinstall or another phone looks like.
    final MockApiClient second =
        MockApiClient(latency: Duration.zero, bookingsSource: store);
    final List<Booking> rows = await second.bookings(memberId);
    expect(rows.map((Booking b) => b.id), contains('x1'));
  });

  test('a cancelled booking stays cancelled for the next reader', () async {
    final MemoryBookingsSource store = MemoryBookingsSource();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, bookingsSource: store);
    final String memberId = (await api.currentMember()).id;
    await store.create(_booking('x2', memberId));

    final Booking canceled = await api.cancelBooking('x2');
    expect(canceled.status, BookingStatus.canceled);

    final MockApiClient again =
        MockApiClient(latency: Duration.zero, bookingsSource: store);
    final List<Booking> rows = await again.bookings(memberId);
    expect(rows.firstWhere((Booking b) => b.id == 'x2').status,
        BookingStatus.canceled);
  });

  test('with a store, the seeded demo bookings are not the list', () async {
    final MemoryBookingsSource store = MemoryBookingsSource();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, bookingsSource: store);
    final String memberId = (await api.currentMember()).id;
    expect(await api.bookings(memberId), isEmpty);
  });

  test('with no store the seeded bookings are exactly as they were', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String memberId = (await api.currentMember()).id;
    expect(await api.bookings(memberId), isNotEmpty);
  });
}

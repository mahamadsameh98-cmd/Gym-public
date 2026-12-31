// The desk's list reads where the member wrote.
//
// A booking is written to `bookings/{id}` before the member is told it exists,
// so a gym dashboard built from this device's memory shows the desk nothing a
// member booked on his own phone. These tests hand the client a source and
// check that the dashboard's «النهاردة» list and its numbers come from it.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/booking/bookings_source.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/dashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A source that fails, to prove the dashboard still answers.
class _BrokenSource extends MemoryBookingsSource {
  _BrokenSource(super.initial);

  @override
  Future<List<Booking>> forGym(String gymId) async {
    throw Exception('rules said no');
  }
}

Booking _booking({
  required String id,
  required String gymId,
  required String memberName,
  required DateTime start,
  String memberId = 'm1',
  BookingStatus status = BookingStatus.confirmed,
}) =>
    Booking(
      id: id,
      code: 'GR-1001-01',
      memberId: memberId,
      memberName: memberName,
      gymId: gymId,
      gymName: 'جيم',
      branchId: '$gymId-b1',
      branchName: 'فرع',
      planId: 'p1',
      planName: 'شهر',
      startDate: start,
      endsAt: start.add(const Duration(days: 30)),
      amount: 500,
      paymentMethod: PaymentMethod.atGym,
      status: status,
      createdAt: start,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  final DateTime today = DateTime.now();
  // Midnight today, not nine in the morning: a test that runs before nine
  // would otherwise be asking about a booking that has not started yet, and
  // the dashboard's «active» count would be zero for the right reason.
  final DateTime todayStart = DateTime(today.year, today.month, today.day);

  test('one gym reads its own bookings and not the gym next door', () async {
    final MemoryBookingsSource source = MemoryBookingsSource(<Booking>[
      _booking(
          id: 'b1', gymId: 'gym-a', memberName: 'سامي', start: todayStart),
      _booking(
          id: 'b2', gymId: 'gym-b', memberName: 'هدى', start: todayStart),
    ]);

    final List<Booking> atA = await source.forGym('gym-a');

    expect(atA.map((Booking b) => b.id), <String>['b1']);
  });

  test('a booking made on the server is on the desk list today', () async {
    final MemoryBookingsSource source = MemoryBookingsSource(<Booking>[
      _booking(
          id: 'b1', gymId: 'gym-real-1', memberName: 'سامي', start: todayStart),
    ]);
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      bookingsSource: source,
    );

    final GymDashboard d = await api.gymDashboard('gym-real-1');

    expect(d.today.map((DashboardBooking b) => b.memberName), <String>['سامي']);
    expect(d.bookingsToday, 1);
    expect(d.activeMembers, 1);
  });

  test('a real gym with nothing booked today says nothing, not sample rows',
      () async {
    final MemoryBookingsSource source = MemoryBookingsSource(<Booking>[
      // Another gym's booking, so the source is alive and the answer is empty
      // for this one.
      _booking(
          id: 'b1', gymId: 'gym-real-2', memberName: 'هدى', start: todayStart),
    ]);
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      bookingsSource: source,
    );

    final GymDashboard d = await api.gymDashboard('gym-real-1');

    expect(d.today, isEmpty);
    expect(d.bookingsToday, 0);
  });

  test('a demo gym keeps its sample rows when the server has none', () async {
    final MockApiClient without = MockApiClient(latency: Duration.zero);
    final MockApiClient withEmpty = MockApiClient(
      latency: Duration.zero,
      bookingsSource: MemoryBookingsSource(),
    );

    final GymDashboard before = await without.gymDashboard('iron-house');
    final GymDashboard after = await withEmpty.gymDashboard('iron-house');

    expect(after.today.length, before.today.length);
    expect(after.bookingsToday, before.bookingsToday);
  });

  test('a source that fails does not take the dashboard down', () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      bookingsSource: _BrokenSource(<Booking>[]),
    );

    final GymDashboard d = await api.gymDashboard('iron-house');

    expect(d.gymId, 'iron-house');
    expect(d.today, isA<List<DashboardBooking>>());
  });
}

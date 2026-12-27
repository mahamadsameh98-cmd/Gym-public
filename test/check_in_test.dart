// Attendance is the record, not a number kept beside it.
//
// The bug this guards: a member checking in at the door has to appear in their
// own visit history and in the gym's footfall for the day, from one write.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/dashboard.dart';
import 'package:gym_reach/models/visit.dart';

void main() {
  test('a check-in writes a visit dated today and moves the gym count',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final GymDashboard before = await api.gymDashboard('iron-house');
    final List<Visit> visitsBefore = await api.visits('m-1');

    final Visit visit = await api.checkIn(
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
    );

    expect(visit.gymId, 'iron-house');
    final DateTime now = DateTime.now();
    expect(visit.startedAt.year, now.year);
    expect(visit.startedAt.month, now.month);
    expect(visit.startedAt.day, now.day);

    final List<Visit> visitsAfter = await api.visits('m-1');
    expect(visitsAfter.length, visitsBefore.length + 1);
    expect(visitsAfter.first.id, visit.id);

    final GymDashboard after = await api.gymDashboard('iron-house');
    expect(after.checkInsToday, before.checkInsToday + 1);
  });

  test('two check-ins are two visits and two on the counter', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final GymDashboard before = await api.gymDashboard('iron-house');
    final List<Visit> visitsBefore = await api.visits('m-1');

    await api.checkIn(gymId: 'iron-house', gymName: 'أيرون هاوس');
    await api.checkIn(gymId: 'iron-house', gymName: 'أيرون هاوس');

    final List<Visit> visitsAfter = await api.visits('m-1');
    final GymDashboard after = await api.gymDashboard('iron-house');
    expect(visitsAfter.length, visitsBefore.length + 2);
    expect(visitsAfter.first.id, isNot(visitsAfter[1].id));
    expect(after.checkInsToday, before.checkInsToday + 2);
  });
}

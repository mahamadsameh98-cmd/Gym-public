// The facilities filter: a gym has to have every facility he picked, and the
// list he sees is the one the filter actually answers.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a facility filter returns only gyms that have it', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Gym> all = await api.gyms();
    expect(all, isNotEmpty);

    // A facility at least one gym has, taken from the data rather than typed.
    String? withPool;
    for (final Gym g in all) {
      final List<String> ids =
          (await api.gymAmenities(g.id)).map((a) => a.id).toList();
      if (ids.contains('pool')) {
        withPool = g.id;
        break;
      }
    }
    expect(withPool, isNotNull,
        reason: 'the demo data should have a gym with a pool to filter on');

    final List<Gym> filtered =
        await api.gyms(query: const GymQuery(amenityIds: <String>{'pool'}));
    expect(filtered, isNotEmpty);
    for (final Gym g in filtered) {
      final List<String> ids =
          (await api.gymAmenities(g.id)).map((a) => a.id).toList();
      expect(ids, contains('pool'), reason: '${g.name} has no pool');
    }
  });

  test('two facilities mean both, not either', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Gym> both = await api.gyms(
        query: const GymQuery(amenityIds: <String>{'pool', 'sauna'}));
    for (final Gym g in both) {
      final List<String> ids =
          (await api.gymAmenities(g.id)).map((a) => a.id).toList();
      expect(ids, containsAll(<String>['pool', 'sauna']));
    }

    final List<Gym> one = await api.gyms(
        query: const GymQuery(amenityIds: <String>{'pool'}));
    // Asking for more can only narrow the list.
    expect(both.length, lessThanOrEqualTo(one.length));
  });

  test('a facility nobody has returns nothing rather than everything', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Gym> rows = await api.gyms(
        query: const GymQuery(amenityIds: <String>{'helipad'}));
    expect(rows, isEmpty);
  });

  test('the filter counts toward the chip', () {
    const GymQuery q = GymQuery(amenityIds: <String>{'pool', 'sauna'});
    expect(q.activeCount, 1);
  });
}

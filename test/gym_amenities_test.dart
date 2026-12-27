// Item 10: the gym writes its own amenities, and the member's gym page shows
// exactly those.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/gym_amenities_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<MockApiClient> openAmenities() async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'amenities', enabled: true);
    return api;
  }

  test('the catalogue offers more than any one gym has', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Amenity> all = await api.amenityCatalogue();
    expect(all.length, greaterThan(8));
    expect(all.map((Amenity a) => a.id), contains('sauna'));
    expect(all.map((Amenity a) => a.id), contains('pool'));
  });

  test('what the gym writes is what the member page shows', () async {
    final MockApiClient api = await openAmenities();
    final List<Amenity> saved = await api.setGymAmenities(
        gymId: 'iron-house', amenityIds: <String>['sauna', 'wifi', 'towel']);
    expect(saved.map((Amenity a) => a.id).toList(),
        <String>['wifi', 'sauna', 'towel']);

    final GymProfile profile = await api.gymProfile('iron-house');
    expect(profile.amenities.map((Amenity a) => a.id).toList(),
        <String>['wifi', 'sauna', 'towel']);
    // An amenity the gym did not claim is gone from its page.
    expect(profile.amenities.map((Amenity a) => a.id), isNot(contains('pool')));
  });

  test('an unknown id is dropped rather than shown as a blank tile', () async {
    final MockApiClient api = await openAmenities();
    final List<Amenity> saved = await api.setGymAmenities(
        gymId: 'iron-house', amenityIds: <String>['sauna', 'jacuzzi']);
    expect(saved.map((Amenity a) => a.id).toList(), <String>['sauna']);
  });

  test('with the amenities capability closed the gym cannot write them',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setProviderGrant(
        providerId: 'p-iron', grant: 'amenities', enabled: false);
    await expectLater(
      api.setGymAmenities(gymId: 'iron-house', amenityIds: <String>['sauna']),
      throwsA(isA<ProfileFailure>()),
    );
    final GymProfile profile = await api.gymProfile('iron-house');
    expect(profile.amenities.map((Amenity a) => a.id), contains('pool'));
  });

  test('an empty list is refused', () async {
    final MockApiClient api = await openAmenities();
    await expectLater(
      api.setGymAmenities(gymId: 'iron-house', amenityIds: <String>[]),
      throwsA(isA<ProfileFailure>()),
    );
  });

  test('amenities written in one session are what the next session reads',
      () async {
    await GymAmenitiesStore().write('iron-house', <String>['cafe', 'open24']);
    final MockApiClient later = MockApiClient(latency: Duration.zero);
    final List<Amenity> shown = await later.gymAmenities('iron-house');
    expect(shown.map((Amenity a) => a.id).toList(), <String>['cafe', 'open24']);
  });
}

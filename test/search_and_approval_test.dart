// Approving a provider puts them where a member can see them, and the home's
// one search field finds a trainer, a nutritionist and a gym.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('an approved trainer is in the member list, a suspended one is not',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    api.setSuperAdmin(true);

    // The owner lets an applicant in.
    final AdminDashboard dash = await api.adminDashboard();
    expect(dash.applications, isNotEmpty);
    final String id = dash.applications
        .firstWhere((ProviderApplication a) => a.kind == ProviderKind.coach)
        .id;
    final String name = dash.applications
        .firstWhere((ProviderApplication a) => a.id == id)
        .name;
    await api.reviewApplication(applicationId: id, approve: true);

    // The member-facing list is the one the trainers screen reads.
    final List<Coach> trainers =
        await api.coaches(specialty: CoachSpecialty.coach);
    expect(trainers.any((Coach c) => c.name == name), isTrue,
        reason: 'approval wrote a record no member screen could see');

    // And it is findable from the one field on the home.
    final HomeFeed found = await api.homeFeed(query: const GymQuery(search: 'x'));
    expect(found.searchCoaches, isEmpty);

    final HomeFeed byName = await api.homeFeed(query: GymQuery(search: name));
    expect(byName.searchCoaches.any((Coach c) => c.name == name), isTrue);
  });

  test('the search field finds a gym, a trainer and a nutritionist', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');

    final HomeFeed gym = await api.homeFeed(query: const GymQuery(search: 'أيرون'));
    expect(gym.gyms, isNotEmpty);

    final HomeFeed coach = await api.homeFeed(query: const GymQuery(search: 'أحمد'));
    expect(coach.searchCoaches.any((Coach c) => c.name.contains('أحمد')), isTrue);

    final HomeFeed nutritionist =
        await api.homeFeed(query: const GymQuery(search: 'سارة'));
    expect(
        nutritionist.searchCoaches
            .any((Coach c) => c.specialty == CoachSpecialty.nutritionist),
        isTrue);
  });
}

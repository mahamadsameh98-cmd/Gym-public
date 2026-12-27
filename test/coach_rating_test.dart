// A star figure exists only when members actually rated the coach, and rating
// him gates on his community now that appointments are gone.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/coach_media_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a coach with no ratings reports none, not a seeded average', () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      coachMedia: MemoryCoachMediaStore(),
    );
    final List<Coach> coaches = await api.coaches();
    for (final Coach c in coaches) {
      expect(c.reviews, 0);
      expect(c.rating, 0);
    }
  });

  test('a member who is not in his community cannot rate him', () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      coachMedia: MemoryCoachMediaStore(),
    );
    expect(await api.canRateProvider('c-ahmed'), isFalse);
    expect(() => api.rateCoach('c-ahmed', 5), throwsStateError);
  });

  test('a coach has no photo until he adds one', () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      coachMedia: MemoryCoachMediaStore(),
    );
    expect(await api.coachPhoto('c-ahmed'), isNull);
  });
}

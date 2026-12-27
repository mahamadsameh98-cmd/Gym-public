import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/training.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a timed session lasts what its sets really take, and counts seconds',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    final TrainingFeed feed = await api.trainingFeed();
    expect(feed.timedWorkouts.length, 6);
    for (final Workout w in feed.timedWorkouts) {
      int seconds = 0;
      for (final Exercise e in w.exercises) {
        expect(e.reps, 0, reason: 'a timed exercise has no reps to count');
        seconds += e.sets * (e.durationSeconds + e.restSeconds);
      }
      expect(w.minutes, (seconds / 60).ceil(),
          reason: '${w.title} should say ${(seconds / 60).ceil()} minutes');
    }
  });
}

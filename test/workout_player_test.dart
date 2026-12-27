import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/training/workout_player_clock.dart';
import 'package:gym_reach/models/training.dart';
import 'package:shared_preferences/shared_preferences.dart';

const moves = <Exercise>[
  Exercise(
      id: 'a',
      name: 'ضغط',
      sets: 1,
      reps: 1,
      durationSeconds: 5,
      restSeconds: 3),
  Exercise(
      id: 'b',
      name: 'سكوات',
      sets: 1,
      reps: 1,
      durationSeconds: 8,
      restSeconds: 0),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('pause freezes elapsed time, rest and workout have independent clocks',
      () {
    final clock = WorkoutPlayerClock(moves)..running = true;
    expect(clock.advance(const Duration(seconds: 2)), isFalse);
    clock.running = false;
    expect(clock.advance(const Duration(minutes: 1)), isFalse);
    expect(clock.seconds, 3);
    clock.running = true;
    expect(clock.advance(const Duration(seconds: 3)), isTrue);
    expect(clock.phase, WorkoutPhase.rest);
    expect(clock.seconds, 3);
    expect(clock.done, ['ضغط']);
    clock.advance(const Duration(seconds: 3));
    expect(clock.current!.id, 'b');
    expect(clock.seconds, 8);
    expect(clock.advance(const Duration(seconds: 8)), isTrue);
    expect(clock.finished, isTrue);
    expect(clock.done, ['ضغط', 'سكوات']);
    expect(clock.running, isFalse);
  });

  test('skip, back and stop do not invent completed movements', () {
    final clock = WorkoutPlayerClock(moves)..running = true;
    expect(clock.skip(), isTrue);
    expect(clock.skipped, ['ضغط']);
    expect(clock.back(), isTrue);
    clock.advance(const Duration(seconds: 5));
    expect(clock.skipped, isEmpty);
    clock.skip();
    expect(clock.current!.id, 'b');
    clock.stop();
    expect(clock.finished, isFalse);
    expect(clock.done, ['ضغط']);
  });

  test('only completed workouts count once and history stays with the member',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('a@example.com');
    final a = await api.currentMember();
    final completed = WorkoutResult(
        id: '1',
        title: 'تمرين',
        at: DateTime.now(),
        done: ['ضغط'],
        skipped: ['سكوات'],
        total: 2,
        finished: true);
    final stopped = WorkoutResult(
        id: '2',
        title: 'تمرين',
        at: DateTime.now(),
        done: ['ضغط'],
        skipped: <String>[],
        total: 2,
        finished: false);
    await api.saveWorkoutResult(a.id, completed);
    await api.saveWorkoutResult(a.id, completed);
    await api.saveWorkoutResult(a.id, stopped);
    expect(await api.workoutHistory(a.id), hasLength(2));
    expect((await api.trainingFeed()).weekDone, 1);
    final restarted = MockApiClient(latency: Duration.zero);
    await restarted.setActiveAccount('a@example.com');
    expect(await restarted.workoutHistory(a.id), hasLength(2));
    await restarted.setActiveAccount('b@example.com');
    expect(await restarted.workoutHistory(a.id), isEmpty);
    expect((await restarted.trainingFeed()).weekDone, 0);
  });
}

// Starting a workout writes a session; finishing it makes it a completion;
// stopping it keeps it and marks it abandoned. The player is the only thing
// that feeds the session record, so these are the paths that matter.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/training/session_from_clock.dart';
import 'package:gym_reach/data/training/workout_session_store.dart';
import 'package:gym_reach/features/training/workout_player_screen.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/models/workout_session.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Workout _workout = Workout(
  id: 'w-1',
  title: 'يوم الضهر',
  categoryId: 'c-1',
  level: 'مبتدئ',
  minutes: 20,
  kcal: 120,
  exercises: <Exercise>[
    Exercise(
        id: 'a', name: 'ضغط', sets: 2, reps: 10, durationSeconds: 4, restSeconds: 1),
    Exercise(
        id: 'b', name: 'سكوات', sets: 1, reps: 12, durationSeconds: 4, restSeconds: 0),
  ],
);

Widget _app(MemoryWorkoutSessionStore store) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: WorkoutPlayerScreen(
          api: MockApiClient(latency: Duration.zero),
          workout: _workout,
          memberId: 'GR-1',
          sessionStore: store,
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('opening the player writes a running session',
      (WidgetTester tester) async {
    final MemoryWorkoutSessionStore store = MemoryWorkoutSessionStore();
    await tester.pumpWidget(_app(store));
    await _settle(tester);

    final WorkoutSession? live = await store.running('GR-1');
    expect(live, isNotNull);
    expect(live!.status, SessionStatus.running);
    expect(live.counts, isFalse);
    expect(live.title, _workout.title);
    expect(live.planId, _workout.id);
  });

  test('only the movements he finished are written, with their sets', () {
    final WorkoutSession empty = WorkoutSession(
      id: 'WS-1',
      memberId: 'GR-1',
      title: _workout.title,
      startedAt: DateTime(2027, 1, 1, 18),
    );
    final WorkoutSession written = sessionFromClock(
      session: empty,
      workout: _workout,
      // He did the first movement and skipped the second.
      doneNames: <String>['ضغط'],
      at: DateTime(2027, 1, 1, 18, 30),
    );

    expect(written.exercises.length, 1);
    expect(written.exercises.single.name, 'ضغط');
    expect(written.exercises.single.sets.length, 2,
        reason: 'the prescription was two sets and he completed the movement');
    expect(written.exercises.single.sets.every((SessionSet s) => s.isDone),
        isTrue);
    expect(written.exercises.single.sets.first.reps, 10);
    // No weight was ever asked for, so none is recorded.
    expect(written.exercises.single.sets.first.weightKg, isNull);
  });

  testWidgets('the session it writes is not a completion until it is finished',
      (WidgetTester tester) async {
    final MemoryWorkoutSessionStore store = MemoryWorkoutSessionStore();
    await tester.pumpWidget(_app(store));
    await _settle(tester);
    final List<WorkoutSession> all = await store.all('GR-1');
    expect(all.length, 1);
    expect(all.single.counts, isFalse);
    expect(all.single.endedAt, isNull);
  });
}

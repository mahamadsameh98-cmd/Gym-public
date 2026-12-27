// The two records, and the one rule that matters: a visit and a session are
// different facts. A member who walks in and trains nothing has a visit and no
// session; a member who trains without checking in has a session and no visit.
// Neither is ever derived from the other.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/gym_visit_store.dart';
import 'package:gym_reach/data/training/workout_session_store.dart';
import 'package:gym_reach/models/visit.dart';
import 'package:gym_reach/models/workout_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

WorkoutSession _session(String memberId, DateTime at, {String? id}) =>
    WorkoutSession(
      id: id ?? 'WS-${at.microsecondsSinceEpoch}',
      memberId: memberId,
      title: 'يوم الضهر',
      startedAt: at,
    );

Visit _visit(String memberId, DateTime at, {String? id}) => Visit(
      id: id ?? 'V-${at.microsecondsSinceEpoch}',
      memberId: memberId,
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: at,
      minutes: 55,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('he walks into the gym and trains nothing: a visit, and no session',
      () async {
    final GymVisitStore visits = MemoryGymVisitStore();
    final WorkoutSessionStore sessions = MemoryWorkoutSessionStore();

    await visits.record(_visit('m1', DateTime(2027, 3, 1, 18)));

    expect((await visits.all('m1')).length, 1);
    expect(await sessions.all('m1'), isEmpty,
        reason: 'a check-in must never create a training session');
  });

  test('he trains without checking in: a session, and no visit', () async {
    final GymVisitStore visits = MemoryGymVisitStore();
    final WorkoutSessionStore sessions = MemoryWorkoutSessionStore();

    final WorkoutSession s =
        await sessions.start(_session('m1', DateTime(2027, 3, 2, 7)));
    await sessions.finish('m1', s.id, DateTime(2027, 3, 2, 8));

    expect(await visits.all('m1'), isEmpty,
        reason: 'a session must never create a gym visit');
    expect((await sessions.all('m1')).single.counts, isTrue);
  });

  test('a started session is kept, resumable, and counts for nothing',
      () async {
    final WorkoutSessionStore store = MemoryWorkoutSessionStore();
    final WorkoutSession s = await store.start(_session('m1', DateTime(2027, 3, 3)));

    // Closed app, reopened: the running session is still there.
    expect((await store.running('m1'))?.id, s.id);
    final WorkoutSession kept = (await store.all('m1')).single;
    expect(kept.status, SessionStatus.running);
    expect(kept.counts, isFalse);
    expect(kept.endedAt, isNull);
  });

  test('starting a second session returns the one already running', () async {
    final WorkoutSessionStore store = MemoryWorkoutSessionStore();
    final WorkoutSession first = await store.start(_session('m1', DateTime(2027, 3, 4)));
    final WorkoutSession second = await store.start(_session('m1', DateTime(2027, 3, 4, 1)));
    expect(second.id, first.id);
    expect((await store.all('m1')).length, 1);
  });

  test('closing it without finishing keeps it and says so', () async {
    final WorkoutSessionStore store = MemoryWorkoutSessionStore();
    final WorkoutSession s = await store.start(_session('m1', DateTime(2027, 3, 5)));
    final WorkoutSession? closed =
        await store.abandon('m1', s.id, DateTime(2027, 3, 5, 1));

    expect(closed, isNotNull);
    expect(closed!.status, SessionStatus.abandoned);
    expect(closed.counts, isFalse);
    expect((await store.all('m1')).single.id, s.id,
        reason: 'an abandoned session must not vanish');
  });

  test('finishing twice does not make two completions', () async {
    final WorkoutSessionStore store = MemoryWorkoutSessionStore();
    final WorkoutSession s = await store.start(_session('m1', DateTime(2027, 3, 6)));
    await store.finish('m1', s.id, DateTime(2027, 3, 6, 1));
    await store.finish('m1', s.id, DateTime(2027, 3, 6, 2));

    final List<WorkoutSession> all = await store.all('m1');
    expect(all.length, 1);
    expect(all.where((WorkoutSession s) => s.counts).length, 1);
  });

  test('a set with no weight is a bodyweight set, not a zero', () async {
    final WorkoutSessionStore store = MemoryWorkoutSessionStore();
    final WorkoutSession s = await store.start(_session('m1', DateTime(2027, 3, 7)));
    final SessionExercise push = SessionExercise(
      exerciseId: 'e-pushup',
      name: 'بوش أب',
      sets: <SessionSet>[
        SessionSet(reps: 12, doneAt: DateTime(2027, 3, 7, 0, 10)),
      ],
    );
    await store.save(s.withExercise(push));

    final SessionExercise read = (await store.all('m1')).single.exercises.single;
    expect(read.sets.single.weightKg, isNull);
    expect(read.bestWeightKg, isNull);
    expect(read.doneSets, 1);
  });

  test('two members never see each other\'s records', () async {
    final WorkoutSessionStore sessions = MemoryWorkoutSessionStore();
    final GymVisitStore visits = MemoryGymVisitStore();
    await sessions.start(_session('m1', DateTime(2027, 3, 8)));
    await visits.record(_visit('m2', DateTime(2027, 3, 8)));

    expect(await sessions.all('m2'), isEmpty);
    expect(await visits.all('m1'), isEmpty);
  });
}

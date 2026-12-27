import '../../models/training.dart';
import '../../models/workout_session.dart';

/// Turns what the player's clock counted into the session record.
///
/// Pure, so it can be tested without a running timer: the mapping from "he
/// finished these movements" to "these exercises with these sets" is the part
/// that decides what a member's history says he did.
///
/// An exercise he did not complete contributes nothing. An exercise he did
/// contributes one set per prescribed set, with the prescribed reps and no
/// weight: this screen never asked for one, and a weight nobody entered is not
/// a zero, it is absent.
WorkoutSession sessionFromClock({
  required WorkoutSession session,
  required Workout workout,
  required Iterable<String> doneNames,
  required DateTime at,
}) {
  final Set<String> done = doneNames.toSet();
  WorkoutSession next = session;
  for (final Exercise e in workout.exercises) {
    if (!done.contains(e.name)) {
      continue;
    }
    next = next.withExercise(SessionExercise(
      exerciseId: e.libraryId ?? e.id,
      name: e.name,
      sets: <SessionSet>[
        for (int i = 0; i < e.sets; i++) SessionSet(reps: e.reps, doneAt: at),
      ],
    ));
  }
  return next;
}

import '../../models/training.dart';

enum WorkoutPhase { exercise, rest, ended }

/// One state machine for natural completion, skipping, and moving back. UI
/// timers only supply elapsed foreground time; they do not own exercise state.
class WorkoutPlayerClock {
  WorkoutPlayerClock(this.exercises)
      : phase = exercises.isEmpty ? WorkoutPhase.ended : WorkoutPhase.exercise,
        remaining = Duration(
            seconds: exercises.isEmpty ? 0 : exercises.first.durationSeconds);

  final List<Exercise> exercises;
  final Set<int> _done = <int>{};
  final Set<int> _skipped = <int>{};
  int index = 0;
  WorkoutPhase phase;
  Duration remaining;
  bool running = false;
  bool finished = false;

  Exercise? get current => exercises.isEmpty ? null : exercises[index];
  Exercise? get next =>
      index + 1 < exercises.length ? exercises[index + 1] : null;
  int get seconds => (remaining.inMilliseconds / 1000).ceil();
  List<String> get done => <String>[
        for (var i = 0; i < exercises.length; i++)
          if (_done.contains(i)) exercises[i].name
      ];
  List<String> get skipped => <String>[
        for (var i = 0; i < exercises.length; i++)
          if (_skipped.contains(i) && !_done.contains(i)) exercises[i].name
      ];
  int get phaseSeconds => phase == WorkoutPhase.rest
      ? current?.restSeconds ?? 0
      : current?.durationSeconds ?? 0;

  /// Returns true when a boundary was crossed. A stall won't skip unseen moves.
  bool advance(Duration elapsed) {
    if (!running || phase == WorkoutPhase.ended) return false;
    remaining -= elapsed;
    if (remaining > Duration.zero) return false;
    if (phase == WorkoutPhase.rest) {
      _move(index + 1);
    } else {
      _done.add(index);
      _skipped.remove(index);
      if (next != null && current!.restSeconds > 0) {
        phase = WorkoutPhase.rest;
        remaining = Duration(seconds: current!.restSeconds);
      } else {
        _move(index + 1);
      }
    }
    return true;
  }

  bool skip() {
    if (phase == WorkoutPhase.ended) return false;
    if (phase == WorkoutPhase.exercise && !_done.contains(index))
      _skipped.add(index);
    _move(index + 1);
    return true;
  }

  bool back() {
    if (phase == WorkoutPhase.ended) return false;
    _move(phase == WorkoutPhase.rest || index == 0 ? index : index - 1);
    return true;
  }

  void stop() {
    running = false;
    phase = WorkoutPhase.ended;
    finished = false;
  }

  void _move(int to) {
    if (to >= exercises.length) {
      phase = WorkoutPhase.ended;
      running = false;
      finished = true;
      remaining = Duration.zero;
    } else {
      index = to;
      phase = WorkoutPhase.exercise;
      remaining = Duration(seconds: current!.durationSeconds);
    }
  }
}

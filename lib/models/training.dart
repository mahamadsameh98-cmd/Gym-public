/// Training side of the app: categories, a workout, and the exercises in it.
///
/// Plain data only. The screens decide how a category looks; nothing here knows
/// about colours or icons.
class WorkoutCategory {
  const WorkoutCategory({
    required this.id,
    required this.name,
    required this.sessions,
    required this.minutes,
  });

  final String id;
  final String name;

  /// How many sessions in the current programme use this category.
  final int sessions;

  /// Typical length of one session, in minutes.
  final int minutes;
}

/// One movement inside a workout.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    this.durationSeconds = 30,
    this.libraryId,
    this.doneSets = 0,
  });

  final String id;
  final String name;
  final int sets;
  final int reps;
  final int restSeconds;
  final int durationSeconds;
  final String? libraryId;

  /// Sets the member has already logged in this session.
  final int doneSets;

  bool get isDone => doneSets >= sets;

  Exercise copyWith({int? doneSets}) => Exercise(
        id: id,
        name: name,
        sets: sets,
        reps: reps,
        restSeconds: restSeconds,
        durationSeconds: durationSeconds,
        libraryId: libraryId,
        doneSets: doneSets ?? this.doneSets,
      );
}

/// A full session.
class Workout {
  const Workout({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.level,
    required this.minutes,
    required this.kcal,
    required this.exercises,
  });

  final String id;
  final String title;
  final String categoryId;
  final String level;
  final int minutes;
  final int kcal;
  final List<Exercise> exercises;

  int get totalSets =>
      exercises.fold<int>(0, (int sum, Exercise e) => sum + e.sets);

  int get doneSets =>
      exercises.fold<int>(0, (int sum, Exercise e) => sum + e.doneSets);

  double get progress => totalSets == 0 ? 0 : doneSets / totalSets;

  Workout copyWith({List<Exercise>? exercises}) => Workout(
        id: id,
        title: title,
        categoryId: categoryId,
        level: level,
        minutes: minutes,
        kcal: kcal,
        exercises: exercises ?? this.exercises,
      );
}

/// Everything the training tab needs in one read.
class TrainingFeed {
  const TrainingFeed({
    required this.categories,
    required this.today,
    required this.streakDays,
    required this.weekDone,
    required this.weekTarget,
    this.timedWorkouts = const <Workout>[],
  });

  final List<WorkoutCategory> categories;
  final Workout today;
  final int streakDays;
  final int weekDone;
  final int weekTarget;

  /// Sessions by muscle group that run on the clock. Empty when the source has
  /// none: the screen shows the section only when there is something in it.
  final List<Workout> timedWorkouts;
}

class WorkoutResult {
  const WorkoutResult(
      {required this.id,
      required this.title,
      required this.at,
      required this.done,
      required this.skipped,
      required this.total,
      required this.finished,
      this.workoutId = ''});
  final String id, title;

  /// The workout this session was run from, so it can be run again.
  ///
  /// Empty on the records written before the player kept it, and on a session
  /// that was not a workout from the library at all. A history row with no
  /// workout behind it offers no repeat rather than guessing one from its
  /// title: two different workouts can share a name.
  final String workoutId;

  bool get repeatable => workoutId.trim().isNotEmpty;
  final DateTime at;
  final List<String> done, skipped;
  final int total;
  final bool finished;
  bool get counts => finished && done.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'at': at.toIso8601String(),
        'done': done,
        'skipped': skipped,
        'finished': finished,
        'total': total,
        'workoutId': workoutId,
      };

  factory WorkoutResult.fromJson(Map<String, dynamic> row) => WorkoutResult(
        id: row['id'] as String,
        title: row['title'] as String,
        at: DateTime.parse(row['at'] as String),
        done: (row['done'] as List<dynamic>).cast<String>(),
        skipped: (row['skipped'] as List<dynamic>).cast<String>(),
        total: row['total'] as int,
        finished: row['finished'] as bool,
        workoutId: row['workoutId'] is String ? row['workoutId'] as String : '',
      );
}

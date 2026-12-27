/// A member's training session: what he did, in the order he did it.
///
/// This is not a gym visit. A visit records that he was in the building; a
/// session records that he trained. Neither is ever inferred from the other:
/// a member who walks in and trains nothing has one visit and no sessions, and
/// a member who trains without checking in has one session and no visits.
///
/// A session counts as completed only when it is finished. Running and
/// abandoned sessions are kept, never dropped: a record that vanishes is worse
/// than one that says it was abandoned, because he remembers starting it.
library;

enum SessionStatus {
  /// Started and not finished. Resumable, and not a completion.
  running,

  /// Finished by the member. The only status anything may count.
  completed,

  /// Started and closed without finishing. Kept, and shown as abandoned.
  abandoned,
}

extension SessionStatusInfo on SessionStatus {
  String get label {
    switch (this) {
      case SessionStatus.running:
        return 'شغّالة';
      case SessionStatus.completed:
        return 'خلصت';
      case SessionStatus.abandoned:
        return 'اتقفلت من غير ما تخلص';
    }
  }
}

/// One set: reps, and a weight when the exercise carried one.
class SessionSet {
  const SessionSet({required this.reps, this.weightKg, this.doneAt});

  final int reps;

  /// Null for a bodyweight set. Zero is a weight and means an empty bar.
  final double? weightKg;

  /// When the member ticked it off. Null means it is planned, not performed.
  final DateTime? doneAt;

  bool get isDone => doneAt != null;

  Map<String, Object?> toJson() => <String, Object?>{
        'reps': reps,
        'weightKg': weightKg,
        'doneAt': doneAt?.toIso8601String(),
      };

  factory SessionSet.fromJson(Map<String, dynamic> row) => SessionSet(
        reps: (row['reps'] as num).toInt(),
        weightKg: (row['weightKg'] as num?)?.toDouble(),
        doneAt: row['doneAt'] == null
            ? null
            : DateTime.parse(row['doneAt'] as String),
      );
}

/// One exercise in a session, with its sets.
class SessionExercise {
  const SessionExercise({
    required this.exerciseId,
    required this.name,
    this.sets = const <SessionSet>[],
  });

  final String exerciseId;
  final String name;
  final List<SessionSet> sets;

  int get doneSets => sets.where((SessionSet s) => s.isDone).length;

  /// The heaviest set he actually did, which is the number a member reads back.
  double? get bestWeightKg {
    double? best;
    for (final SessionSet s in sets) {
      final double? w = s.weightKg;
      if (!s.isDone || w == null) continue;
      if (best == null || w > best) best = w;
    }
    return best;
  }

  SessionExercise withSet(SessionSet set) => SessionExercise(
        exerciseId: exerciseId,
        name: name,
        sets: <SessionSet>[...sets, set],
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'exerciseId': exerciseId,
        'name': name,
        'sets': sets.map((SessionSet s) => s.toJson()).toList(),
      };

  factory SessionExercise.fromJson(Map<String, dynamic> row) => SessionExercise(
        exerciseId: row['exerciseId'] as String,
        name: row['name'] as String,
        sets: <SessionSet>[
          for (final dynamic s in (row['sets'] as List<dynamic>? ?? <dynamic>[]))
            SessionSet.fromJson(s as Map<String, dynamic>),
        ],
      );
}

/// One member's session.
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.memberId,
    required this.title,
    required this.startedAt,
    this.planId,
    this.endedAt,
    this.status = SessionStatus.running,
    this.exercises = const <SessionExercise>[],
  });

  final String id;
  final String memberId;
  final String title;

  /// The plan this came from, when it came from one. Null for a free session.
  final String? planId;

  final DateTime startedAt;

  /// When it was finished or closed. Null while it runs.
  final DateTime? endedAt;

  final SessionStatus status;
  final List<SessionExercise> exercises;

  /// The only question anything else may ask: does this count as a training
  /// session? A running or abandoned record does not, however many sets it has.
  bool get counts => status == SessionStatus.completed;

  /// From the clock, never typed.
  Duration? get duration =>
      endedAt == null ? null : endedAt!.difference(startedAt);

  int get doneSets =>
      exercises.fold(0, (int sum, SessionExercise e) => sum + e.doneSets);

  WorkoutSession withExercise(SessionExercise exercise) => WorkoutSession(
        id: id,
        memberId: memberId,
        title: title,
        planId: planId,
        startedAt: startedAt,
        endedAt: endedAt,
        status: status,
        exercises: <SessionExercise>[...exercises, exercise],
      );

  WorkoutSession withStatus(SessionStatus next, DateTime at) => WorkoutSession(
        id: id,
        memberId: memberId,
        title: title,
        planId: planId,
        startedAt: startedAt,
        endedAt: next == SessionStatus.running ? null : at,
        status: next,
        exercises: exercises,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'memberId': memberId,
        'title': title,
        'planId': planId,
        'startedAt': startedAt.toIso8601String(),
        'endedAt': endedAt?.toIso8601String(),
        'status': status.name,
        'exercises': exercises.map((SessionExercise e) => e.toJson()).toList(),
      };

  factory WorkoutSession.fromJson(Map<String, dynamic> row) => WorkoutSession(
        id: row['id'] as String,
        memberId: row['memberId'] as String,
        title: row['title'] as String,
        planId: row['planId'] as String?,
        startedAt: DateTime.parse(row['startedAt'] as String),
        endedAt: row['endedAt'] == null
            ? null
            : DateTime.parse(row['endedAt'] as String),
        status: SessionStatus.values.firstWhere(
          (SessionStatus s) => s.name == row['status'],
          orElse: () => SessionStatus.running,
        ),
        exercises: <SessionExercise>[
          for (final dynamic e
              in (row['exercises'] as List<dynamic>? ?? <dynamic>[]))
            SessionExercise.fromJson(e as Map<String, dynamic>),
        ],
      );
}

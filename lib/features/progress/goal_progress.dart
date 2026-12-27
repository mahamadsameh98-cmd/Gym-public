/// How far a member has moved toward one goal, and what to say when the
/// numbers cannot answer honestly.
///
/// A goal has one metric and one target: fat mass for a fat-loss goal, SMM for
/// a muscle-gain goal, weight for a weight goal. Progress is
/// (latest - start) / (target - start). The awkward cases are the point of
/// this file, because each of them has a number that would be easy to print
/// and wrong to print:
///
/// - one measurement is not a trend, so there is no percentage at all;
/// - a move the wrong way is 0 percent with the distance said out loud, never
///   a negative number dressed as progress;
/// - a target equal to the start is not a goal, it is a missing goal.
library;

/// What the ring should show.
enum GoalState {
  /// Two or more measurements and a real goal: the ring has a percentage.
  progress,

  /// One measurement only. No percentage exists yet.
  needsTwoReadings,

  /// The member is behind his starting point: the ring stays at zero, because
  /// a ring cannot draw a negative, and the page says how far behind he is.
  behindStart,

  /// He reached the target. The ring fills and the page says so; the number
  /// does not run past what the ring can show.
  reached,

  /// The goal has no target to reach: start equals target, or nothing is set.
  noGoal,
}

class GoalProgress {
  const GoalProgress({
    required this.state,
    this.percent = 0,
    this.start,
    this.latest,
    this.target,
    this.awayBy,
    this.moved,
  });

  final GoalState state;

  /// 0 to 100, and only when [state] is [GoalState.progress].
  final int percent;

  final double? start;
  final double? latest;
  final double? target;

  /// How far behind the starting point he is, when he is.
  final double? awayBy;

  /// The change since the previous reading. The percentage falls with it, and
  /// the sentence on the page names both so the two always agree.
  final double? moved;

  /// The distance still to go, or null when there is nothing to measure.
  double? get remaining {
    if (start == null || latest == null || target == null) {
      return null;
    }
    final double left = (target! - latest!).abs();
    return double.parse(left.toStringAsFixed(1));
  }

  /// Works out what the page may say. [readings] is every measurement of the
  /// goal's metric, oldest first.
  static GoalProgress of({
    required List<double> readings,
    required double? target,
    required bool higherIsBetter,
  }) {
    if (readings.isEmpty || target == null) {
      return const GoalProgress(state: GoalState.noGoal);
    }
    final double start = readings.first;
    if ((target - start).abs() < 0.05) {
      // The target is where he already is: that is not a goal, and dividing by
      // it would produce a number that means nothing.
      return GoalProgress(
        state: GoalState.noGoal,
        start: start,
        latest: readings.last,
        target: target,
      );
    }
    if (readings.length < 2) {
      // One point is not a trend. Zero percent here would be a claim about
      // progress that a single measurement cannot make.
      return GoalProgress(
        state: GoalState.needsTwoReadings,
        start: start,
        latest: start,
        target: target,
      );
    }
    final double latest = readings.last;
    final double previous = readings[readings.length - 2];
    final double span = target - start;
    final double travelled = latest - start;
    final double ratio = travelled / span;
    final double moved = double.parse(
        (latest - previous).toStringAsFixed(1));
    if (ratio < 0) {
      // Behind the starting point: the ring stays at zero and the page says
      // how far behind, because a ring cannot draw a negative.
      return GoalProgress(
        state: GoalState.behindStart,
        percent: 0,
        start: start,
        latest: latest,
        target: target,
        awayBy: double.parse(travelled.abs().toStringAsFixed(1)),
        moved: moved,
      );
    }
    if (ratio >= 1) {
      return GoalProgress(
        state: GoalState.reached,
        percent: 100,
        start: start,
        latest: latest,
        target: target,
        moved: moved,
      );
    }
    // The real percentage, every time: it rises and falls with the readings,
    // and it is only zero when he is back at his starting point.
    return GoalProgress(
      state: GoalState.progress,
      percent: (ratio * 100).round().clamp(0, 100),
      start: start,
      latest: latest,
      target: target,
      moved: moved,
    );
  }
}

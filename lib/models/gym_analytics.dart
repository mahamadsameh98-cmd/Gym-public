/// One bar of a chart: a month or a branch, and the number it holds.
class GymCount {
  const GymCount({required this.label, required this.value});

  final String label;
  final int value;
}

/// What a gym's own records can say about it, and nothing more.
///
/// Every number here is a count over booking records: a member's period at this
/// gym, when it started, when it runs out, and which branch it was bought at.
/// Two of the analytics the brief asks for are not here, and the model says so
/// rather than drawing a zero: a gym keeps no visit history beyond today's
/// check-ins, so there is no attendance trend to draw, and there is no
/// collections record, so there is no revenue.
class GymAnalytics {
  const GymAnalytics({
    required this.gymId,
    required this.asOf,
    required this.activeMembers,
    required this.endingSoon,
    required this.newMembersByMonth,
    required this.membersByBranch,
    required this.renewedMembers,
    required this.lapsedMembers,
    required this.checkInsToday,
    required this.periodsCounted,
  });

  final String gymId;
  final DateTime asOf;

  /// Members whose period has started and has not run out.
  final int activeMembers;

  /// Of those, the ones running out within a week.
  final int endingSoon;

  /// New periods started, one bar per month, oldest first.
  final List<GymCount> newMembersByMonth;

  /// Active members per branch. A member counts at the branch he bought at.
  final List<GymCount> membersByBranch;

  /// Members with a second period at this gym: the ones who came back.
  final int renewedMembers;

  /// Members whose last period ran out and who did not start another.
  final int lapsedMembers;

  /// Check-ins recorded at the door today. The only attendance the gym keeps.
  final int checkInsToday;

  /// How many booking records every figure above was counted from, so the page
  /// can say what it is standing on.
  final int periodsCounted;

  bool get hasHistory => periodsCounted > 0;
}

/// One member a gym's share code brought in.
class GymShareSignup {
  const GymShareSignup({
    required this.email,
    required this.name,
    required this.points,
    required this.at,
  });

  final String email;
  final String name;

  /// Points this gym has given him so far. Zero until the gym rewards him.
  final int points;
  final DateTime at;
}

/// One points entry a gym wrote against a member.
class GymPointsEntry {
  const GymPointsEntry({
    required this.gymId,
    required this.gymName,
    required this.points,
    required this.at,
  });

  final String gymId;
  final String gymName;

  /// Points added in this entry. Always positive: a gym gives, it does not
  /// take back.
  final int points;
  final DateTime at;
}

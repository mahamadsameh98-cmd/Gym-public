/// A gym asking to turn the gold stars it holds into Premium days.
///
/// The gym asks and states how many stars it is exchanging. It never sets the
/// days: the platform writes those and approves, because the rate belongs to
/// the platform and not to the gym.
enum RedemptionStatus { pending, approved }

class RedemptionRequest {
  const RedemptionRequest({
    required this.id,
    required this.gymId,
    required this.gymName,
    required this.stars,
    required this.requestedAt,
    this.premiumDays = 0,
    this.status = RedemptionStatus.pending,
  });

  final String id;
  final String gymId;
  final String gymName;

  /// The gold stars the gym is exchanging.
  final int stars;
  final DateTime requestedAt;

  /// What the platform decided the stars are worth. Zero until it approves.
  final int premiumDays;
  final RedemptionStatus status;

  RedemptionRequest approved(int days) => RedemptionRequest(
        id: id,
        gymId: gymId,
        gymName: gymName,
        stars: stars,
        requestedAt: requestedAt,
        premiumDays: days,
        status: RedemptionStatus.approved,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'gymName': gymName,
        'stars': stars,
        'requestedAt': requestedAt.toIso8601String(),
        'premiumDays': premiumDays,
        'status': status.name,
      };

  static RedemptionRequest? fromJson(Map<String, dynamic> json) {
    final Object? id = json['id'];
    final Object? gymId = json['gymId'];
    final Object? stars = json['stars'];
    final Object? requestedAt = json['requestedAt'];
    if (id is! String || gymId is! String || stars is! int || requestedAt is! String) {
      return null;
    }
    return RedemptionRequest(
      id: id,
      gymId: gymId,
      gymName: json['gymName'] is String ? json['gymName'] as String : '',
      stars: stars,
      requestedAt: DateTime.tryParse(requestedAt) ?? DateTime.now(),
      premiumDays: json['premiumDays'] is int ? json['premiumDays'] as int : 0,
      status: json['status'] == 'approved'
          ? RedemptionStatus.approved
          : RedemptionStatus.pending,
    );
  }
}

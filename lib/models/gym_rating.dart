/// Why a member may not rate a gym right now.
///
/// The rules live here rather than on the button: a screen can hide the stars,
/// but the data layer still refuses a rating that breaks one of these, and both
/// read the same enum.
enum GymRatingBlock {
  /// He may rate it now.
  none,

  /// He never subscribed to this gym.
  notSubscribed,

  /// The subscription is still running; the rating opens when the period ends.
  notFinished,

  /// He ended the subscription early, so it does not earn a rating.
  canceled,

  /// He already rated this gym once.
  alreadyRated,
}

extension GymRatingBlockMessage on GymRatingBlock {
  /// What the member reads. Empty when there is nothing to explain.
  String get message {
    switch (this) {
      case GymRatingBlock.none:
        return '';
      case GymRatingBlock.notSubscribed:
        return 'تقدر تقيّم الجيم بعد ما تشترك فيه وتخلص المدة.';
      case GymRatingBlock.notFinished:
        return 'الاشتراك لسه شغال. التقييم يفتح بعد ما المدة تخلص.';
      case GymRatingBlock.canceled:
        return 'الاشتراك ده اتلغى قبل ما المدة تخلص، فمش بيتقيّم.';
      case GymRatingBlock.alreadyRated:
        return 'قيّمت الجيم ده قبل كده، والتقييم مرة واحدة.';
    }
  }
}

/// One member's rating of one gym.
///
/// The gym's own stars are the ones members leave here; the number a gym is
/// listed with is not a separate figure that can drift away from them.
class GymRating {
  const GymRating({
    required this.id,
    required this.gymId,
    required this.memberId,
    required this.memberName,
    required this.stars,
    required this.createdAt,
    this.note = '',
    this.ownerReply = '',
    this.repliedAt,
  });

  final String id;
  final String gymId;
  final String memberId;
  final String memberName;

  /// One to five stars.
  final int stars;

  /// Optional words the member left with the stars.
  final String note;
  final DateTime createdAt;

  /// What the gym wrote back, in its own words. Empty until it answers.
  final String ownerReply;

  /// When it answered. Null when there is no reply.
  final DateTime? repliedAt;

  bool get replied => ownerReply.trim().isNotEmpty;

  GymRating withReply(String reply, DateTime at) => GymRating(
        id: id,
        gymId: gymId,
        memberId: memberId,
        memberName: memberName,
        stars: stars,
        createdAt: createdAt,
        note: note,
        ownerReply: reply,
        repliedAt: reply.trim().isEmpty ? null : at,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'memberId': memberId,
        'memberName': memberName,
        'stars': stars,
        'note': note,
        'ownerReply': ownerReply,
        if (repliedAt != null) 'repliedAt': repliedAt!.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  static GymRating? fromJson(Map<String, dynamic> json) {
    final Object? id = json['id'];
    final Object? gymId = json['gymId'];
    final Object? memberId = json['memberId'];
    final Object? stars = json['stars'];
    final Object? createdAt = json['createdAt'];
    if (id is! String ||
        gymId is! String ||
        memberId is! String ||
        stars is! int ||
        createdAt is! String) {
      return null;
    }
    final DateTime? at = DateTime.tryParse(createdAt);
    if (at == null) {
      return null;
    }
    return GymRating(
      id: id,
      gymId: gymId,
      memberId: memberId,
      memberName: json['memberName'] is String
          ? json['memberName'] as String
          : '',
      stars: stars,
      note: json['note'] is String ? json['note'] as String : '',
      createdAt: at,
      ownerReply:
          json['ownerReply'] is String ? json['ownerReply'] as String : '',
      repliedAt: json['repliedAt'] is String
          ? DateTime.tryParse(json['repliedAt'] as String)
          : null,
    );
  }
}

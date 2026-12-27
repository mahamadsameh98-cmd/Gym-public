import '../util/format.dart';
/// One subscription a member held at one gym, with the two facts the rating
/// rule needs: when the period ran out, and whether he ended it early.
///
/// A member can hold several of these over time, at different gyms. The current
/// membership answers "what is he paying for now"; this record answers "what did
/// he actually complete", which is what earns a rating.
class MemberSubscription {
  const MemberSubscription({
    required this.memberId,
    required this.gymId,
    required this.gymName,
    required this.startedAt,
    required this.endsAt,
    this.canceledAt,
  });

  final String memberId;
  final String gymId;
  final String gymName;
  final DateTime startedAt;

  /// The moment the period runs out. Exclusive: it is the instant after the
  /// last usable day, so no screen prints it. Read [endsOn] instead.
  final DateTime endsAt;

  /// The last day he can walk in. Every surface prints this one, so a 30-day
  /// period that starts on 16 December reads as ending on 14 January whether
  /// it is the current card or the history row.
  DateTime get endsOn => lastUsableDay(endsAt);

  /// Set when the member ended it early. Null means he let it run.
  final DateTime? canceledAt;

  bool get canceled => canceledAt != null;

  /// True once the period has run out on its own, without a cancellation.
  bool completedAt(DateTime now) => !canceled && !now.isBefore(endsAt);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'memberId': memberId,
        'gymId': gymId,
        'gymName': gymName,
        'startedAt': startedAt.toIso8601String(),
        'endsAt': endsAt.toIso8601String(),
        if (canceledAt != null) 'canceledAt': canceledAt!.toIso8601String(),
      };

  static MemberSubscription? fromJson(Map<String, dynamic> json) {
    final Object? memberId = json['memberId'];
    final Object? gymId = json['gymId'];
    final Object? startedAt = json['startedAt'];
    final Object? endsAt = json['endsAt'];
    if (memberId is! String ||
        gymId is! String ||
        startedAt is! String ||
        endsAt is! String) {
      return null;
    }
    final DateTime? start = DateTime.tryParse(startedAt);
    final DateTime? end = DateTime.tryParse(endsAt);
    if (start == null || end == null) {
      return null;
    }
    final Object? canceledAt = json['canceledAt'];
    return MemberSubscription(
      memberId: memberId,
      gymId: gymId,
      gymName: json['gymName'] is String ? json['gymName'] as String : '',
      startedAt: start,
      endsAt: end,
      canceledAt: canceledAt is String ? DateTime.tryParse(canceledAt) : null,
    );
  }
}

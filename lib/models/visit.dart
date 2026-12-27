/// One gym visit: when, where, how long, and how the member rated it.
class Visit {
  const Visit({
    required this.id,
    this.memberId = '',
    required this.gymId,
    required this.gymName,
    required this.startedAt,
    required this.minutes,
    this.rating,
    this.note = '',
  });

  final String id;

  /// Whose visit it is. Set when the visit is stored for a member; empty on the
  /// records the gym's own screens build, which are about the gym, not a member.
  final String memberId;

  final String gymId;
  final String gymName;
  final DateTime startedAt;
  final int minutes;

  /// One to five stars, or null when the member has not rated it.
  final int? rating;
  final String note;

  bool get rated => rating != null;

  Visit copyWith({int? rating, String? note, String? memberId}) => Visit(
        id: id,
        memberId: memberId ?? this.memberId,
        gymId: gymId,
        gymName: gymName,
        startedAt: startedAt,
        minutes: minutes,
        rating: rating ?? this.rating,
        note: note ?? this.note,
      );
}

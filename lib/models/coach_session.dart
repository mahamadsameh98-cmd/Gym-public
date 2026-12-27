/// Booking a session with a coach. The flow is: the session type, then a real
/// slot from the coach's availability, then a summary with the price and the
/// cancellation rule, then payment. Payment confirms the booking immediately:
/// there is no waiting for the coach to accept, because that would hold the
/// member's money for nothing.
library;

enum SessionKind { single, pack }

extension SessionKindInfo on SessionKind {
  String get label {
    switch (this) {
      case SessionKind.single:
        return 'حصة واحدة';
      case SessionKind.pack:
        return 'باقة حصص';
    }
  }
}

/// What the coach sells. A pack is priced per session as well as in total, so
/// the member can see what the saving actually is.
class CoachSessionOffer {
  const CoachSessionOffer({
    required this.id,
    required this.kind,
    required this.title,
    required this.sessions,
    required this.price,
    this.durationDays,
  });

  final String id;
  final SessionKind kind;
  final String title;

  /// 1 for a single session, 4 for a pack.
  final int sessions;

  /// Total price in EGP.
  final int price;

  /// How long the package runs, in days, as the offer stores it.
  ///
  /// Days and not months: the offer says 30 or 31 itself, so nothing here does
  /// calendar arithmetic that could disagree with the paper the member was
  /// sold. Null when the offer has no duration, and then no period is shown
  /// rather than a guess.
  final int? durationDays;

  int get perSession => (price / sessions).round();
}

/// One bookable slot on the coach's calendar.
class CoachPolicy {
  const CoachPolicy({
    this.freeCancelHours = 24,
    this.coachCancelRefunds = true,
    this.needsApproval = false,
  });

  /// How long before the session a member can cancel and still get it all back.
  final int freeCancelHours;

  /// Whether a session the coach calls off is refunded in full.
  final bool coachCancelRefunds;

  /// Whether a paid session sits until the coach accepts it. The summary tells
  /// the member it confirms immediately, which is this flag being false.
  final bool needsApproval;

  static const CoachPolicy standard = CoachPolicy();

  /// The one sentence the member reads before paying, and after.
  ///
  /// It stops at the member's own cancellation. Who cancelled and what happens
  /// to the coach's side is a rule he has not set, and a sentence that answers
  /// a question nobody asked is a promise the app cannot keep.
  String get refundRule =>
      'إلغاء قبل $freeCancelHours ساعة من الحصة بيرجّع المبلغ كامل.';
}

class PackagePeriod {
  const PackagePeriod({required this.start, required this.end});

  /// The period for [offer] booked on [on], or null when the offer carries no
  /// duration: a period we cannot compute is not shown at all.
  static PackagePeriod? of(CoachSessionOffer? offer, DateTime on) {
    final int? days = offer?.durationDays;
    // One day is a single session, not a package: a line that says «من 21
    // ديسمبر لـ21 ديسمبر» tells the member nothing and reads like a mistake.
    if (days == null || days <= 1) {
      return null;
    }
    final DateTime start = DateTime(on.year, on.month, on.day);
    return PackagePeriod(
      start: start,
      // The last day of the package, not the day after it: a 30-day package
      // bought on the 1st runs through the 30th, which is what the member
      // counts when he asks whether it is still running.
      end: start.add(Duration(days: days - 1)),
    );
  }

  final DateTime start;
  final DateTime end;

  bool isRunningOn(DateTime when) {
    final DateTime day = DateTime(when.year, when.month, when.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  /// Days left including today, never negative.
  int daysLeftOn(DateTime when) {
    final DateTime day = DateTime(when.year, when.month, when.day);
    final int left = end.difference(day).inDays + 1;
    return left < 0 ? 0 : left;
  }

  static const List<String> _monthsAr = <String>[
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  /// «من 1 يناير لـ30 يناير»: one wording, so the member's screen and the
  /// coach's list cannot describe the same package two ways.
  String get label => 'من ${_day(start)} لـ${_day(end)}';

  static String _day(DateTime d) {
    const List<String> latin = <String>['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    final String day = d.day
        .toString()
        .split('')
        .map((String c) => latin[int.parse(c)])
        .join();
    return '$day ${_monthsAr[d.month - 1]}';
  }

  PackagePeriod copyWith({DateTime? start, DateTime? end}) =>
      PackagePeriod(start: start ?? this.start, end: end ?? this.end);
}

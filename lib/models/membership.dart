import '../util/format.dart';

/// Lifecycle of a membership, mirroring the states the gym panel uses.
enum MembershipStatus {
  active,
  expiring,
  frozen,
  overdue,
  expired,
  canceled,
  newMember,
}

extension MembershipStatusLabel on MembershipStatus {
  String get label {
    switch (this) {
      case MembershipStatus.active:
        return 'نشط';
      case MembershipStatus.expiring:
        return 'هتنتهي';
      case MembershipStatus.frozen:
        // "موقوف" rather than "متجمد": at small sizes the old word read as
        // "متجدد", which says the opposite of paused.
        return 'موقوف';
      case MembershipStatus.overdue:
        return 'متأخر';
      case MembershipStatus.expired:
        return 'منتهي';
      case MembershipStatus.canceled:
        return 'ملغي';
      case MembershipStatus.newMember:
        return 'جديد';
    }
  }
}

/// A pause in progress.
///
/// Pausing freezes what is left; it never adds a day. The pause was asked for
/// [days], and it stops protecting the membership after that, so a pause that
/// is left running longer than it was set for starts the clock again on its
/// own instead of quietly banking days nobody paid for.
class MembershipHold {
  const MembershipHold({
    required this.frozenAt,
    required this.remainingDays,
    required this.days,
  });

  /// The moment the pause started.
  final DateTime frozenAt;

  /// Whole days left at that moment.
  final int remainingDays;

  /// How long the pause was set for.
  final int days;

  /// Days left as of [now]: the frozen figure, less any time the pause has run
  /// past [days]. Never more than it started with.
  int remainingAt(DateTime now) {
    final double elapsed = now.difference(frozenAt).inMinutes / (60 * 24);
    final double over = elapsed > days ? elapsed - days : 0;
    final int left = (remainingDays - over).floor();
    return left < 0 ? 0 : left;
  }

  /// True once the pause has run past the days it was set for.
  bool lapsedAt(DateTime now) =>
      now.difference(frozenAt).inMinutes > days * 24 * 60;
}

/// A member's subscription at one gym.
class Membership {
  const Membership({
    required this.id,
    required this.memberId,
    required this.gymId,
    required this.planId,
    required this.planName,
    required this.status,
    required this.startedAt,
    required DateTime endsAt,
    required this.visits,
    required this.paid,
    this.hold,
  }) : _endsAt = endsAt;

  final String id;
  final String memberId;
  final String gymId;
  final String planId;
  final String planName;
  final MembershipStatus status;
  final DateTime startedAt;

  /// The exclusive end the arithmetic keeps. Private on purpose: a screen may
  /// not print it. Read [endsOn] or [endLabel] instead, so the member is never
  /// shown a day he cannot use.
  final DateTime _endsAt;
  final int visits;
  final int paid;

  /// Set while a pause is running.
  final MembershipHold? hold;

  bool get frozen => hold != null;

  /// Days until the end, rounded to the nearest day. Negative once it has
  /// lapsed.
  int get daysLeft => daysLeftAt(DateTime.now());

  /// The same count from a given instant, so a test can move the clock without
  /// reaching for the raw end date.
  int daysLeftAt(DateTime now) {
    final MembershipHold? h = hold;
    if (h != null) {
      return h.remainingAt(now);
    }
    return (_endsAt.difference(now).inHours / 24).round();
  }

  bool get endsSoon => daysLeft >= 0 && daysLeft <= 7;

  /// Whether ending it is on the table at all: only in the first day. After
  /// that, closing a membership is a conversation with the gym, so the card
  /// does not offer a link for it.
  bool canEndAt(DateTime now) =>
      !frozen && now.difference(startedAt) < const Duration(hours: 24);

  /// Whether renewing is on the table: the last two days, and not while a
  /// pause is running. Before that it would only offer to replace days he has
  /// already paid for.
  bool get canRenew => !frozen && daysLeft <= 2;

  /// The date the membership will end if it is resumed now: while a pause runs
  /// that is today plus what is left, so the date on the card never claims days
  /// the member has not got.
  DateTime get endDate {
    final MembershipHold? h = hold;
    if (h != null) {
      return DateTime.now().add(Duration(days: h.remainingAt(DateTime.now())));
    }
    return _endsAt;
  }

  /// The last day the member can actually use, which is the only end date a
  /// screen may print.
  DateTime get endsOn => lastUsableDay(endDate);

  /// The last day he can use, not the exclusive date the arithmetic keeps.
  String get endLabel {
    final DateTime last = lastUsableDay(endDate);
    return '${last.day} ${_arabicMonths[last.month - 1]}';
  }

  static const List<String> _arabicMonths = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
}

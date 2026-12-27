/// One member whose subscription is close to its last day.
///
/// The provider sees the name, the plan and the last usable day: enough to
/// write to that member before the subscription ends, and nothing more.
class ExpiringMember {
  const ExpiringMember({
    required this.id,
    required this.name,
    required this.planName,
    required this.endsAt,
  });

  final String id;
  final String name;
  final String planName;

  /// The exclusive end. Screens print [lastDay].
  final DateTime endsAt;

  /// The last day the member can use, which is the end minus one day.
  DateTime get lastDay => endsAt.subtract(const Duration(days: 1));

  int daysLeftAt(DateTime now) {
    final int days = endsAt.difference(now).inHours;
    final int rounded = (days / 24).ceil();
    return rounded < 0 ? 0 : rounded;
  }
}

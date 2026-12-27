// What a purchase is called, and how long the member has to change his mind.
//
// The code is a name for one purchase, not a key to it. It opens nothing on its
// own: a screenshot of it grants no access to anything, which is the property
// the member's own code was asked to have and the same rule applies here.
//
// The window is a rule on the purchase record, not a button state: inside the
// first day the member may end the purchase, and after it the control is gone
// rather than greyed out and explained away.

import '../../models/member_subscription.dart';

/// How long after a purchase the member may still end it himself.
const Duration kPurchaseCancelWindow = Duration(hours: 24);

/// A stable, human-readable name for one purchase: the gym and the day.
///
/// Deterministic, so the same purchase always reads the same and a printed
/// code still matches the row it came from a week later.
String purchaseCodeFor(MemberSubscription period) {
  final DateTime day = period.startedAt.toLocal();
  final String date = '${day.year.toString().padLeft(4, '0')}'
      '${day.month.toString().padLeft(2, '0')}'
      '${day.day.toString().padLeft(2, '0')}';
  final int h = _hash('${period.gymId}|$date') % 0x10000;
  final String tail = h.toRadixString(16).toUpperCase().padLeft(4, '0');
  return 'GR-$tail-$date';
}

/// True while the member may still end this purchase himself.
bool canCancelPurchase(MemberSubscription period, DateTime now) {
  if (period.canceled) {
    return false;
  }
  final Duration since = now.difference(period.startedAt);
  return !since.isNegative && since < kPurchaseCancelWindow;
}

/// The days left on a purchase, never below zero.
int daysLeftOn(MemberSubscription period, DateTime now) {
  final DateTime endOfLastDay =
      period.endsOn.add(const Duration(days: 1));
  final int days = endOfLastDay.difference(now).inDays;
  return days < 0 ? 0 : days;
}

int _hash(String value) {
  int h = 7;
  for (final int code in value.codeUnits) {
    h = (h * 31 + code) & 0x7fffffff;
  }
  return h;
}

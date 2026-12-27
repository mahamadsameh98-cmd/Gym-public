// How much is left, in words that do not lie on the last day.
//
// A daily pass bought in the morning has nine hours on it and no whole days.
// Rounding that to «0 يوم» tells a member his running subscription is over,
// which is the same class of fault as a bar drawn against zero: a figure the
// screen printed without computing it from anything he can check.

import '../../models/membership.dart';
import '../../util/format.dart';

String daysLeftLabel(Membership m) {
  final int days = m.daysLeft;
  if (m.frozen) {
    return countLabel(days, 'أيام', 'يوم', 'يومين');
  }
  if (days < 0) {
    return 'خلص';
  }
  if (days == 0) {
    return 'آخر يوم';
  }
  return countLabel(days, 'أيام', 'يوم', 'يومين');
}

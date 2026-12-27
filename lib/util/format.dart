/// Small formatters shared by every screen, so money and dates look the same
/// everywhere. No intl dependency: the app is Arabic only for now.
library;

const List<String> _months = <String>[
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

const List<String> _weekdays = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// 2000 -> "2,000 ج.م"
String egp(int value) {
  final String digits = value.abs().toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      out.write(',');
    }
    out.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}$out ج.م';
}

/// 2000 -> "2,000" (for places where the unit is printed separately).
String thousands(int value) {
  final String digits = value.abs().toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      out.write(',');
    }
    out.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}$out';
}

/// 420 out of 1700 -> "420 من 1700": what was eaten first, the target second.
///
/// A slash between two numbers reverses in an Arabic paragraph, and the bidi
/// isolate that was supposed to hold it did not take on the device: "3/5" was
/// drawn "5/3". An Arabic word between the numbers cannot be reversed, so the
/// pair is written with "من" and reads the same on every renderer.
/// "18 من 190". When the pair carries a unit, pass it, so the unit sits next
/// to its own number: "18 جرام من 190 جرام". A bare "18 من 190 جرام" reorders under
/// right-to-left and reads as the wrong figure first.
String overTarget(num value, num target, [String unit = '']) {
  if (unit.isEmpty) {
    return '${value.round()} من ${target.round()}';
  }
  return '${value.round()} $unit من ${target.round()} $unit';
}

/// 42 -> "42". Arabic-Indic digits, for numbers that sit inside Arabic copy.
String arabicDigits(int value) {
  // One numeral system across the app, and the owner chose Latin: a price, a
  // count and a date read the same way on every screen. The name stays because
  // every call site already asks this function for its digits.
  return value.toString();
}

/// The last day a period that ends at [endsAt] can actually be used. Periods
/// are stored as start + days, so the stored end is exclusive and every screen
/// that promises a date to the member prints this instead of the stored one.
DateTime lastUsableDay(DateTime endsAt) =>
    DateTime(endsAt.year, endsAt.month, endsAt.day)
        .subtract(const Duration(days: 1));

/// 2026-12-11 -> "11 ديسمبر"
String dayMonth(DateTime date) => '${date.day} ${_months[date.month - 1]}';

/// 2026-12-11 -> "11 ديسمبر 2026"
String fullDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// 2026-12-11 -> "الخميس"
String weekdayName(DateTime date) => _weekdays[date.weekday - 1];

/// "11 ديسمبر - 10 يناير"
String dateRange(DateTime from, DateTime to) =>
    '${dayMonth(from)} - ${dayMonth(to)}';

/// "النهاردة" / "بكرة" / "الخميس"
String relativeDay(DateTime date) {
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime day = DateTime(date.year, date.month, date.day);
  final int diff = day.difference(today).inDays;
  if (diff == 0) {
    return 'النهاردة';
  }
  if (diff == 1) {
    return 'بكرة';
  }
  if (diff == -1) {
    return 'امبارح';
  }
  return weekdayName(date);
}

/// "6:14 م", the way a member reads a time on their own card.
String clockTime(DateTime at) {
  final int hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final String minute = at.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${at.hour < 12 ? 'ص' : 'م'}';
}

/// Consecutive visit days ending today or yesterday. One definition, so the
/// training tab and the progress screen can never print two different streaks.
int visitStreak(Iterable<DateTime> visits, {DateTime? now}) {
  final DateTime today = _dayOf(now ?? DateTime.now());
  final List<DateTime> days = visits.map(_dayOf).toSet().toList()
    ..sort((DateTime a, DateTime b) => b.compareTo(a));
  if (days.isEmpty) return 0;
  if (today.difference(days.first).inDays > 1) return 0;
  int run = 1;
  for (int i = 1; i < days.length; i++) {
    if (days[i - 1].difference(days[i]).inDays != 1) break;
    run++;
  }
  return run;
}

DateTime _dayOf(DateTime at) => DateTime(at.year, at.month, at.day);

/// "3 تمارين" / "1 تمرين": Arabic plural for a count of 3 to 10.
/// A count with its noun, in the form Arabic actually uses. [two] is required:
/// Arabic has a dual, so two of anything is its own word, and a call site that
/// cannot supply one has not decided what it is counting.
String countLabel(int n, String few, String one, String two) {
  if (n == 2) {
    return '$n $two';
  }
  return (n >= 3 && n <= 10) ? '$n $few' : '$n $one';
}

/// A phone number, an order reference or a code, kept as one left-to-right run.
///
/// In a right-to-left line the platform's bidi algorithm regroups the digits
/// and the number reads in the wrong order: 02 2735 1144 prints as
/// 1144 2735 02. Wrapping the run in an isolate keeps the digits as they were
/// written, without changing the direction of the words around it.
String ltr(String value) => '\u2066$value\u2069';

/// One decimal at most, with no trailing zero: a difference computed in doubles
/// comes out as 4.400000000000006, and a member reading his own progress should
/// never see the machine's arithmetic.
String plainFigure(double value) {
  final double rounded = double.parse(value.toStringAsFixed(1));
  return rounded == rounded.roundToDouble()
      ? rounded.toStringAsFixed(0)
      : rounded.toStringAsFixed(1);
}

/// A day and a month, for a chart axis: 1 ديسمبر.
String shortDate(DateTime date) {
  const List<String> months = <String>[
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
  return '${date.day} ${months[date.month - 1]}';
}

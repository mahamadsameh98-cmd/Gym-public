/// The weekly measurement sheet, shaped like the paper one the nutritionists
/// already use: six numbers a week, four weeks to a month.
library;

/// The six things measured. Weight is in kilograms, the rest in centimetres.
enum MeasurePoint {
  weight('الوزن', 'كجم'),
  chest('الصدر', 'سم'),
  waist('الوسط', 'سم'),
  hips('الأرداف', 'سم'),
  arm('الذراع', 'سم'),
  thigh('الفخذ', 'سم');

  const MeasurePoint(this.label, this.unit);

  final String label;
  final String unit;
}

/// One week's numbers, as the member entered them.
class MeasurementWeek {
  const MeasurementWeek({
    required this.label,
    required this.date,
    required this.values,
  });

  final String label;
  final String date;
  final Map<MeasurePoint, double> values;

  double? of(MeasurePoint p) => values[p];
}

/// The member's sheet for the month: the weeks already filled, and the week the
/// form is asking for now.
class MeasurementSheet {
  const MeasurementSheet({
    required this.memberName,
    required this.sex,
    required this.heightCm,
    required this.weeks,
  });

  final String memberName;

  /// "male" or "female": decides which figure the form draws.
  final String sex;
  final int heightCm;

  /// Oldest first.
  final List<MeasurementWeek> weeks;

  bool get isFemale => sex == 'female';

  MeasurementWeek? get last => weeks.isEmpty ? null : weeks.last;

  /// The week the member is filling: the count so far, plus one.
  String get nextLabel => 'الأسبوع ${weeks.length + 1}';
}

/// One member as their nutritionist sees them: whether this week's numbers are
/// in, and the weeks behind them.
class MemberSheet {
  MemberSheet({
    required this.id,
    required this.name,
    required this.goal,
    required this.targetKcal,
    required this.submittedThisWeek,
    required this.weeks,
    this.reminded = false,
  });

  final String id;
  final String name;

  /// The goal word and the calorie target are the record. The label the
  /// nutritionist reads is built from them, so the number in the label, the
  /// number in the plan and the number in the day total cannot drift apart.
  final String goal;
  final int targetKcal;

  String get planLabel => '$goal $targetKcal';
  final bool submittedThisWeek;
  final List<MeasurementWeek> weeks;

  /// Whether the nutritionist has sent this week's reminder.
  bool reminded;

  MeasurementWeek? get last => weeks.isEmpty ? null : weeks.last;
}

/// The member's weekly food log: what was actually eaten, written by them,
/// read by the nutritionist. The fields are the sheet's own: day, meal, what,
/// portion, and a note.
class FoodLogEntry {
  const FoodLogEntry({
    required this.id,
    required this.day,
    required this.meal,
    required this.what,
    required this.portion,
    this.note = '',
    this.kcal = 0,
  });

  final String id;
  final String day;
  final String meal;
  final String what;
  final String portion;
  final String note;

  /// Rough calories for the line, so the day can be totalled. Zero when the
  /// member left it out: the log never invents a number.
  final int kcal;
}

class FoodLog {
  const FoodLog({
    required this.weekLabel,
    required this.days,
    required this.entries,
    required this.targetKcal,
  });

  final String weekLabel;

  /// The week's days, in order, so the log reads like the paper sheet.
  final List<String> days;
  final List<FoodLogEntry> entries;

  /// The plan's daily target, so the day can be read against it.
  final int targetKcal;

  int totalOn(String day) =>
      on(day).fold(0, (int sum, FoodLogEntry e) => sum + e.kcal);

  List<FoodLogEntry> on(String day) =>
      entries.where((FoodLogEntry e) => e.day == day).toList();
}

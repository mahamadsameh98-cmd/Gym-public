/// What to say when he opens the app, decided by the hour on his own clock.
///
/// The night is the case that goes wrong: at one in the morning «صباح الخير» is
/// a greeting from a different part of the day, and a greeting that is wrong
/// reads worse than no greeting at all. Morning starts at four, which is when
/// people who are awake at that hour mean it.
abstract final class Greeting {
  /// The hour the morning greeting starts.
  static const int morningFrom = 4;

  /// The hour the morning greeting ends.
  static const int morningUntil = 12;

  static String forHour(int hour) {
    final int h = hour % 24;
    final bool morning = h >= morningFrom && h < morningUntil;
    return morning ? 'صباح الخير' : 'مساء الخير';
  }

  static String now([DateTime? at]) => forHour((at ?? DateTime.now()).hour);
}

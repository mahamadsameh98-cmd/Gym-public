import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/util/format.dart';

void main() {
  test('a value over its target reads value first', () {
    final String s = overTarget(18, 170);
    expect(s.indexOf('18'), lessThan(s.indexOf('170')),
        reason: 'eaten comes before the target');
  });

  test('an Arabic word sits between the numbers, so nothing can flip them', () {
    // A slash between two numbers reversed on the device and the bidi isolate
    // did not hold it. A word cannot be reversed.
    final String s = overTarget(420, 1700);
    expect(s, '420 من 1700');
    expect(s.contains('/'), isFalse);
    expect(s.indexOf('420'), lessThan(s.indexOf('1700')));
  });

  test('a streak counts consecutive days and stops at a gap', () {
    final DateTime now = DateTime(2026, 12, 11);
    expect(
        visitStreak(<DateTime>[
          DateTime(2026, 12, 10),
          DateTime(2026, 12, 9),
          DateTime(2026, 12, 5),
        ], now: now),
        2);
    expect(visitStreak(<DateTime>[DateTime(2026, 12, 1)], now: now), 0,
        reason: 'a streak that ended nine days ago is not running');
    expect(visitStreak(<DateTime>[], now: now), 0);
  });

  test('one streak for the whole app', () {
    // The training tab and the progress screen must print the same number.
    final DateTime now = DateTime(2026, 12, 11);
    final List<DateTime> visits = <DateTime>[
      DateTime(2026, 12, 10),
      DateTime(2026, 12, 9),
    ];
    expect(visitStreak(visits, now: now), 2);
  });

  test('three to ten takes the plural, eleven takes the singular', () {
    expect(countLabel(3, 'تمارين', 'تمرين', 'تمرينين'), '3 تمارين');
    expect(countLabel(1, 'تمارين', 'تمرين', 'تمرينين'), '1 تمرين');
    expect(countLabel(12, 'تمارين', 'تمرين', 'تمرينين'), '12 تمرين');
  });

  test('two takes the dual, because Arabic has one', () {
    expect(countLabel(2, 'تمارين', 'تمرين', 'تمرينين'), '2 تمرينين');
    expect(countLabel(2, 'أيام', 'يوم', 'يومين'), '2 يومين');
  });
}

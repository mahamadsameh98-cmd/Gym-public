// The greeting follows the real hour, and the hours that break are the ones
// nobody tests: just after midnight, and the boundary itself.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/util/greeting.dart';

void main() {
  test('one in the morning is not morning', () {
    expect(Greeting.forHour(0), 'مساء الخير');
    expect(Greeting.forHour(1), 'مساء الخير');
    expect(Greeting.forHour(3), 'مساء الخير');
  });

  test('morning starts at four and ends at noon', () {
    expect(Greeting.forHour(3), 'مساء الخير');
    expect(Greeting.forHour(4), 'صباح الخير');
    expect(Greeting.forHour(11), 'صباح الخير');
    expect(Greeting.forHour(12), 'مساء الخير');
  });

  test('the late hours are evening, not morning', () {
    expect(Greeting.forHour(18), 'مساء الخير');
    expect(Greeting.forHour(22), 'مساء الخير');
    expect(Greeting.forHour(23), 'مساء الخير');
  });

  test('every hour of the day answers with one of the two', () {
    for (int h = 0; h < 24; h++) {
      expect(<String>['صباح الخير', 'مساء الخير'], contains(Greeting.forHour(h)));
    }
  });

  test('a clock past midnight wraps rather than falling off', () {
    expect(Greeting.forHour(24), Greeting.forHour(0));
    expect(Greeting.forHour(25), Greeting.forHour(1));
  });
}

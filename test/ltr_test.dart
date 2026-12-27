import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/util/format.dart';

void main() {
  test('a number is isolated as one left-to-right run', () {
    final String out = ltr('02 2735 1144');
    expect(out.startsWith('\u2066'), isTrue);
    expect(out.endsWith('\u2069'), isTrue);
    expect(out.contains('02 2735 1144'), isTrue);
  });
}

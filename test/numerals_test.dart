// One numeral system, enforced.
//
// A price, a count and a date on the same screen have to read the same way, so
// every number in the app is written with Latin digits. This test fails if an
// Arabic-Indic digit (U+0660..U+0669) creeps back into lib/.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/ carries no Arabic-Indic digits', () {
    final RegExp arabicIndic = RegExp('[\u0660-\u0669]');
    final List<String> offenders = <String>[];
    for (final FileSystemEntity entity
        in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final List<String> lines = entity.readAsLinesSync();
      for (int i = 0; i < lines.length; i++) {
        if (arabicIndic.hasMatch(lines[i])) {
          offenders.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: 'Latin digits everywhere: $offenders');
  });
}

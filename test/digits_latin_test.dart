import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One numeral system across the app, and it is Latin: the owner's call.
///
/// A screen that writes ٠١٢٣ instead of 0123 makes the same number read two
/// ways in two places, and a date next to a price look like two different
/// apps. This walks the source so a stray conversion cannot come back.
void main() {
  test('no screen writes Arabic-Indic digits', () {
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
          offenders.add('${entity.path}:${i + 1}  ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'digits are Latin everywhere; these lines disagree:\n'
            '${offenders.join('\n')}');
  });
}

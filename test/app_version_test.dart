import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_version.dart';

void main() {
  test('the version on screen is the version in pubspec', () {
    final List<String> lines = File('pubspec.yaml').readAsLinesSync();
    final String version = lines
        .firstWhere((String l) => l.startsWith('version:'))
        .split(':')[1]
        .trim()
        .split('+')
        .first;
    expect(appVersion, version);
  });
}

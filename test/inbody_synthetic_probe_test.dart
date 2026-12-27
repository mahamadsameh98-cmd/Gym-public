// A probe, not a gate: what the parser makes of a photographed InBody270 sheet,
// field by field.
//
// The sheet is synthetic (test/fixtures/inbody-synthetic-sheet.png) and the dump
// is tesseract's read of it. The values below are what that sheet carries, so a
// value the parser places that is not on the sheet fails here even when it looks
// plausible: that is the fault class that matters.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

import 'support/synthetic_sheet.dart';

void main() {
  test('the synthetic InBody270 sheet, field by field', () {
    final List<TextRow> rows = syntheticRows(loadSyntheticDump());
    final InBodyRead read = parseInBody(rows);
    final Set<String> tokens = syntheticSheetTokens();

    // What the synthetic sheet says. Made-up values for a made-up member, and
    // the only numbers this test knows.
    // Keys must be real field names: a typo would count as "empty" and hide a
    // wrong value, which is the fault this probe exists to catch.
    const Map<String, double> truth = <String, double>{
      'weight': 68.5,
      'skeletalMuscle': 30.4,
      'bodyFatMass': 15.1,
      'bodyFatPercent': 22.0,
      'bodyWater': 41.2,
      'visceralFat': 7,
      'bmi': 23.1,
      'height': 172,
      'age': 31,
      'waistHip': 0.87,
      'inBodyScore': 78,
      'targetWeight': 62.0,
      'fatControl': -6.5,
      'muscleControl': 0.0,
      'bmr': 1512,
    };

    for (final String name in truth.keys) {
      expect(InBodyField.values.where((InBodyField f) => f.name == name),
          isNotEmpty,
          reason: '"$name" is not a field, so its line would count as empty');
    }
    int landed = 0;
    int wrong = 0;
    int empty = 0;
    final List<String> wrongFields = <String>[];
    truth.forEach((String name, double want) {
      final InBodyField? field =
          InBodyField.values.where((InBodyField f) => f.name == name).firstOrNull;
      final double? got = field == null ? null : read.of(field);
      if (got == null) {
        empty++;
        return;
      }
      // A value is only right if the sheet shows it, whatever the table says.
      final String shown = got == got.roundToDouble()
          ? got.toStringAsFixed(0)
          : got.toString();
      final bool onSheet = tokens.contains(shown) ||
          tokens.contains(shown.replaceAll('.0', '')) ||
          tokens.any((String w) => w.startsWith(shown));
      if (!onSheet || (got - want).abs() > 0.05) {
        wrong++;
        wrongFields.add('$name got $got, sheet says $want'
            '${onSheet ? '' : ', and $shown is not on the sheet'}');
        return;
      }
      landed++;
    });

    // ignore: avoid_print
    print('SYNTHETIC SHEET: landed $landed of ${truth.length}, wrong $wrong, '
        'empty $empty, rows ${rows.length}');
    for (final String line in wrongFields) {
      // ignore: avoid_print
      print('  WRONG $line');
    }
    for (final InBodyField f in InBodyField.values) {
      final double? got = read.of(f);
      if (got != null) {
        // ignore: avoid_print
        print('  PLACED ${f.name} = $got');
      }
    }
    expect(rows, isNotEmpty);
  });
}

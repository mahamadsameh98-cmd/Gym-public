// A fictitious printed InBody sheet, laid out the way the real ones are.
//
// The real sheet is a table: the label on the left with its unit in brackets,
// the measured value in the middle, and the normal range on the right, with a
// tilde between the two ends of the range. The name, the id and the date are
// fictitious; nothing here is anybody's measurement.
//
// This is the shape the phone's text recognition hands to the parser, and it is
// the shape that decides whether "the camera does not read the InBody" is a
// camera fault or a parser fault.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

const String _sheet = '''
InBody Test Result
ID: 0000-00            Date 2026.12.18
Height 178.0 cm        Age 28

Body Weight (kg)                82.4      55.0~72.0
Skeletal Muscle Mass (kg)       35.1      30.0~38.0
Body Fat Mass (kg)              18.6      10.0~20.0
Body Fat (%)                    22.6      10.0~20.0
BMI (kg/m2)                     26.0      18.5~25.0
Visceral Fat Level              9         1~9
Total Body Water (L)            44.2      35.0~45.0
Basal Metabolic Rate (kcal)     1650      1500~1800
''';

void main() {
  test('the value column is read, and the range beside it is not', () {
    final InBodyRead read = parseInBodyText(_sheet);
    expect(read.of(InBodyField.weight), 82.4);
    expect(read.of(InBodyField.skeletalMuscle), 35.1);
    expect(read.of(InBodyField.bodyFatMass), 18.6);
    expect(read.of(InBodyField.bodyFatPercent), 22.6);
    expect(read.of(InBodyField.bmi), 26.0);
    expect(read.of(InBodyField.visceralFat), 9);
    expect(read.of(InBodyField.bodyWater), 44.2);
    expect(read.of(InBodyField.bmr), 1650);
  });

  test('no range end is ever read as the measurement', () {
    final InBodyRead read = parseInBodyText(_sheet);
    // 55.0, 30.0, 10.0 and 18.5 are the left ends of the ranges on this sheet.
    final Iterable<double?> values =
        InBodyField.values.map((InBodyField f) => read.of(f));
    expect(values, isNot(contains(55.0)));
    expect(values, isNot(contains(30.0)));
    expect(values, isNot(contains(18.5)));
  });
}

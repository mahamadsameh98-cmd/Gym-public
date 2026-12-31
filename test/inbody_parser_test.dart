import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

void main() {
  test('a printed English report is read field by field', () {
    const String text = '''
InBody 570
ID: 4821-77            Date: 2026-12-14
Height 178.0 cm        Age 28

Body Weight            82.4 kg
Skeletal Muscle Mass   35.1 kg
Body Fat Mass          18.6 kg
Body Fat               22.6 %
Total Body Water       44.2 %
Visceral Fat Level     9
BMI                    26.0
''';
    final InBodyRead read = parseInBodyText(text);
    expect(read.of(InBodyField.weight), 82.4);
    expect(read.of(InBodyField.skeletalMuscle), 35.1);
    expect(read.of(InBodyField.bodyFatMass), 18.6);
    expect(read.of(InBodyField.bodyFatPercent), 22.6);
    expect(read.of(InBodyField.bodyWater), 44.2);
    expect(read.of(InBodyField.visceralFat), 9);
    expect(read.of(InBodyField.bmi), 26.0);
    // The fields this sheet does not print are asked for, not invented.
    expect(read.toCheck, isNot(contains(InBodyField.weight)));
    expect(read.toCheck, contains(InBodyField.bmr));
  });

  test('an Arabic report with Arabic-Indic digits is read', () {
    const String text = '''
نتيجة إن بودي
الوزن            ٧٩٫٥ كجم
نسبة الدهون      ٢٤٫١ %
العضلات          ٣٣٫٨ كجم
''';
    final InBodyRead read = parseInBodyText(text);
    expect(read.of(InBodyField.weight), 79.5);
    expect(read.of(InBodyField.bodyFatPercent), 24.1);
    expect(read.of(InBodyField.skeletalMuscle), 33.8);
  });

  test('a number on the line after its label is not that label\'s value', () {
    const String text = '''
Body Weight
82.4
Body Fat Mass 18.6 kg
''';
    final InBodyRead read = parseInBodyText(text);
    // Taking the next line's number is how a segmental column's figure ended
    // up in the weight field. It is not read at all now.
    expect(read.of(InBodyField.weight), isNull);
    expect(read.toCheck, contains(InBodyField.weight));
    expect(read.of(InBodyField.bodyFatMass), 18.6);
  });

  test('a number beside only the reference band is the reading', () {
    // With its unit the number is the reading, even with the reference band
    // further along the line.
    final InBodyRead anchored =
        parseInBodyText('Body Fat  22.6 %   10.0 ~ 20.0');
    expect(anchored.of(InBodyField.bodyFatPercent), 22.6);

    // Without a unit either: a printed InBody sheet puts the unit in brackets
    // after the label and prints the band beside the value, so requiring a
    // unit meant every row of every real sheet came back suspect and the
    // member faced a form the app refused to fill. The band is not a second
    // reading, so the number stands — and he still confirms it on the next
    // screen, which is where a wrong number is caught.
    final InBodyRead bare = parseInBodyText('Body Fat  22.6   10.0 ~ 20.0');
    expect(bare.of(InBodyField.bodyFatPercent), 22.6);
  });

  test('a segmental row fills the nearest number and says to check it', () {
    // A row with a reading, a reference band and two segmental numbers. The
    // band is not a reading, so it is dropped; what is left is three numbers,
    // and the box takes the one beside the label — marked, because it is a
    // choice and not a reading.
    final InBodyRead read =
        parseInBodyText('Body Fat  22.6   10.0 ~ 20.0   21.1   23.9');
    expect(read.of(InBodyField.bodyFatPercent), 22.6);
    expect(read.toCheck, contains(InBodyField.bodyFatPercent));
  });

  test('a field the report does not print stays out instead of guessing', () {
    const String text = 'Body Weight 82.4 kg';
    final InBodyRead read = parseInBodyText(text);
    expect(read.of(InBodyField.weight), 82.4);
    expect(read.values.containsKey(InBodyField.bodyFatPercent), isFalse);
    expect(read.toCheck, contains(InBodyField.bodyFatPercent));
  });

  realSheetTests();
  photographedSheetTests();

  test('no text at all reads nothing and asks for everything', () {
    final InBodyRead read = parseInBodyText('   ');
    expect(read.isEmpty, isTrue);
    expect(read.toCheck.length, InBodyField.values.length);
  });

  // The lines a real phone's reader produced on a real InBody270 sheet:
  // «EBody Fat Mass<g) 60 24.0» and «755 Fat Control 14.9 kg (kg)». The words
  // are damaged, but the row is still that field's row and the number is on it.
  test('a label the camera glued a stray letter to still gives its number', () {
    final InBodyRead read = parseInBodyText(
      'Body Weight (kg) 60.6\n'
      'EBody Fat Mass<g) 60 24.0\n'
      '755 Fat Control 14.9 kg (kg)',
    );
    expect(read.of(InBodyField.weight), 60.6);
    expect(read.of(InBodyField.fatControl), 14.9);
    // Two numbers on the row, and only one of them can be a fat mass beside a
    // 60.6 kg body: the band printed next to the reading is not the reading.
    expect(read.of(InBodyField.bodyFatMass), 24.0);
    // Filled, but flagged: the member is the one who checks it.
    expect(read.toCheck, contains(InBodyField.bodyFatMass));
  });

  test('two numbers that both fit: the nearest one is filled, marked', () {
    // No weight to judge the row by, and both numbers are ones a fat mass
    // could be. The box gets the number beside the label — the sheet prints the
    // reading there and the reference further right — and says to check it.
    final InBodyRead read = parseInBodyText('Body Fat Mass 12.0 24.0');
    expect(read.of(InBodyField.bodyFatMass), 12.0);
    expect(read.toCheck, contains(InBodyField.bodyFatMass));
  });

  test('a label one letter off never fills a box', () {
    final InBodyRead read = parseInBodyText('Body Fat Mase 16.8');
    expect(read.of(InBodyField.bodyFatMass), isNull);
    expect(read.suspects[InBodyField.bodyFatMass], isNotNull);
  });
}

extension on InBodyRead {
  double? of(InBodyField field) => values[field]?.value;
}

// A real sheet is a table: a label column, a value column, and a reference
// range column that is full of numbers that look exactly like values. These
// tests are the shape a camera actually produces, not one label per line.
/// One printed row. Every row sits on its own band of the page: the parser
/// reads position, so rows that shared a height would be one row to it.
int _rowIndex = 0;
TextRow row(List<String> cells) {
  final double top = (_rowIndex++) * 20.0;
  // Each cell is one or more printed words, laid out inside the cell's band:
  // that is what the recogniser hands back, one element per word.
  const List<double> starts = <double>[0, 165, 240, 330, 400, 470, 540, 610];
  final List<TextWord> words = <TextWord>[];
  for (int i = 0; i < cells.length; i++) {
    final List<String> parts = cells[i].split(' ');
    double x = starts[i];
    for (final String part in parts) {
      final double width = 6.0 * part.length;
      words.add(TextWord(
        part,
        TextBox(left: x, top: top, right: x + width, bottom: top + 14),
      ));
      x += width + 4;
    }
  }
  return TextRow(words);
}

void mainRealSheet() {}

void realSheetTests() {
  test('a real sheet: the value column wins over the reference range', () {
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Weight', '73.4', '55.0~72.0']),
      row(<String>['Height', '165', 'cm']),
      row(<String>['Age', '25']),
      row(<String>['BMI', '27.0', '18.5~25.0']),
      row(<String>['Percent Body Fat', '26.4', '%', '10.0~20.0']),
      row(<String>['Body Fat Mass', '19.4', 'kg']),
      row(<String>['Skeletal Muscle Mass', '30.5', 'kg']),
      row(<String>['Visceral Fat Level', '7']),
      row(<String>['Waist Hip Ratio', '0.92']),
      row(<String>['InBody Score', '73']),
      row(<String>['Basal Metabolic Rate', '1537', 'kcal']),
    ]);

    expect(read.of(InBodyField.weight), 73.4);
    expect(read.of(InBodyField.height), 165);
    expect(read.of(InBodyField.age), 25);
    expect(read.of(InBodyField.bmi), 27.0);
    expect(read.of(InBodyField.bodyFatPercent), 26.4);
    expect(read.of(InBodyField.bodyFatMass), 19.4);
    expect(read.of(InBodyField.skeletalMuscle), 30.5);
    expect(read.of(InBodyField.visceralFat), 7);
    expect(read.of(InBodyField.waistHip), 0.92);
    expect(read.of(InBodyField.inBodyScore), 73);
    expect(read.of(InBodyField.bmr), 1537);
  });

  test('target weight and weight control are not the weight', () {
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Target Weight', '63.6', 'kg']),
      row(<String>['Weight Control', '-9.8', 'kg']),
      row(<String>['Fat Control', '-9.8', 'kg']),
      row(<String>['Muscle Control', '0.0', 'kg']),
      row(<String>['Weight', '73.4', 'kg']),
    ]);

    expect(read.of(InBodyField.weight), 73.4);
    expect(read.of(InBodyField.targetWeight), 63.6);
    expect(read.of(InBodyField.fatControl), -9.8);
    expect(read.of(InBodyField.muscleControl), 0.0);
  });

  test('the segmental table cannot claim the body fat field', () {
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Segmental Fat Mass', '3.1', '3.2', '19.4']),
      row(<String>['Body Fat Mass', '19.4', 'kg']),
    ]);
    expect(read.of(InBodyField.bodyFatMass), 19.4);
  });

  test('body fat mass is not the body fat percentage', () {
    // The sheet prints both, one above the other. «Body Fat» followed by
    // «Mass» is a weight in kilograms, and printing it into the percentage box
    // is a plausible number in the wrong field: the fault a member cannot see
    // and a coach would act on.
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Body Fat Mass', '15.1', 'kg']),
      row(<String>['Percent Body Fat', '22.0', '%']),
    ]);
    expect(read.of(InBodyField.bodyFatMass), 15.1);
    expect(read.of(InBodyField.bodyFatPercent), 22.0);

    // And with the percentage line missing, the mass must not fill it.
    final InBodyRead onlyMass = parseInBody(<TextRow>[
      row(<String>['Body Fat Mass', '15.1', 'kg']),
    ]);
    expect(onlyMass.of(InBodyField.bodyFatPercent), isNull);
  });

  test('a range where the value should be leaves the field empty', () {
    // The value column was not read, so the first thing after the label is the
    // reference band. That is not a weight.
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Weight', '55.0~72.0']),
    ]);
    expect(read.of(InBodyField.weight), isNull);
    expect(read.toCheck, contains(InBodyField.weight));
  });

  test('a range split into three words is still a range', () {
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Weight', '55.0', '~', '72.0']),
    ]);
    expect(read.of(InBodyField.weight), isNull);
  });
}

// The sheet the owner photographed: an InBody 120, values in a middle column
// with the reference band to their right, and a bar chart above it whose axis
// is full of numbers that are not readings.
void photographedSheetTests() {
  test('the photographed InBody 120 reads every field the owner read', () {
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Total Body Water', '30.6', 'L', '(33.7~41.2)']),
      row(<String>['Protein', '10.8', 'kg', '(9.8~11.0)']),
      row(<String>['Minerals', '3.67', 'kg', '(3.12~3.81)']),
      row(<String>['Body Fat Mass', '19.4', 'kg', '(12.7~14.4)']),
      row(<String>['Weight', '73.4', 'kg', '(55.0~68.0)']),
      row(<String>['BMI', '27.0', 'kg/m2', '(18.5~25.0)']),
      row(<String>['PBF', '26.4', '%', '(10.0~20.0)']),
      row(<String>['Skeletal Muscle Mass', '30.5', 'kg']),
      row(<String>['Visceral Fat Level', '7', '(1~9)']),
      row(<String>['InBody Score', '73', '/100', 'Points']),
      row(<String>['Target Weight', '63.6', 'kg']),
      row(<String>['Fat Control', '-9.8', 'kg']),
      row(<String>['Muscle Control', '0.0', 'kg']),
      row(<String>['Basal Metabolic Rate', '1537', 'kcal']),
      row(<String>['Waist-Hip Ratio', '0.92']),
      row(<String>['Height', '165', 'cm']),
      row(<String>['Age', '25']),
    ]);

    expect(read.of(InBodyField.weight), 73.4);
    expect(read.of(InBodyField.skeletalMuscle), 30.5);
    expect(read.of(InBodyField.bodyFatMass), 19.4);
    expect(read.of(InBodyField.bodyFatPercent), 26.4);
    expect(read.of(InBodyField.visceralFat), 7);
    expect(read.of(InBodyField.bmi), 27.0);
    expect(read.of(InBodyField.bodyWater), 30.6);
    expect(read.of(InBodyField.inBodyScore), 73);
    expect(read.of(InBodyField.targetWeight), 63.6);
    expect(read.of(InBodyField.fatControl), -9.8);
    expect(read.of(InBodyField.muscleControl), 0.0);
    expect(read.of(InBodyField.bmr), 1537);
    expect(read.of(InBodyField.waistHip), 0.92);
    expect(read.of(InBodyField.height), 165);
    expect(read.of(InBodyField.age), 25);
  });

  test('a bar chart axis is not a weight', () {
    // The Muscle-Fat Analysis block prints its axis beside the row's label:
    // 55, 68, 73.4, 90, 100, 110. Nothing there carries a unit, so none of it
    // is filled in as the member's weight.
    final InBodyRead read = parseInBody(<TextRow>[
      row(<String>['Weight', 'kg', '55.0', '68.0', '73.4', '90.0', '100.0']),
    ]);
    expect(read.of(InBodyField.weight), isNull);
    expect(read.toCheck, contains(InBodyField.weight));
  });

  test('the history table at the foot never fills a field', () {
    // The foot of a real sheet repeats the field names with older readings.
    // A weight taken from there is a stale number written into his profile,
    // and it looks exactly like today's.
    final List<TextRow> rows = _rowsAt(<double, List<String>>{
      100.0: <String>['Body', 'Weight', '(kg)', '75.5', '50.9', '~', '68.9'],
      140.0: <String>[
        'Skeletal',
        'Muscle',
        'Mass',
        '(kg)',
        '28.9',
        '23.0',
        '~',
        '31.0'
      ],
      700.0: <String>['Body', 'Composition', 'History'],
      740.0: <String>['Weight', '(kg)', '75.4'],
      780.0: <String>['BMI', '(kg/m2)', '29.7'],
    });

    final InBodyRead read = parseInBody(rows);

    // Today's weight, from the top of the page.
    expect(read.of(InBodyField.weight), 75.5);
    expect(read.of(InBodyField.skeletalMuscle), 28.9);
    // BMI exists only in the history table: it stays empty rather than
    // borrowing an old number.
    expect(read.of(InBodyField.bmi), isNull);
    expect(read.toCheck, contains(InBodyField.bmi));
  });
}

/// Rows built at fixed heights, so a test can say "this is the foot of the
/// page" the way the camera would.
List<TextRow> _rowsAt(Map<double, List<String>> rows) {
  final List<TextRow> out = <TextRow>[];
  rows.forEach((double y, List<String> words) {
    out.add(TextRow(<TextWord>[
      for (int i = 0; i < words.length; i++)
        TextWord(
          words[i],
          TextBox(
            left: i * 60.0,
            top: y,
            right: i * 60.0 + 50,
            bottom: y + 14,
          ),
        ),
    ]));
  });
  return out;
}

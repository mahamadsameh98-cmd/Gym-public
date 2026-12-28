// What the model would be sent, before and after the personal block is cut.

// A render harness, not a check: tagged so the suite skips it.
@Tags(<String>['shots'])

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/personal_header.dart';
import 'package:image/image.dart' as img;

/// A sheet built the way a report is printed: the person's block at the top,
/// the measured numbers under it.
img.Image _sheet() {
  final img.Image page = img.Image(width: 1240, height: 1500);
  img.fill(page, color: img.ColorRgb8(255, 255, 255));
  img.drawString(page, 'InBody 570  Result Sheet',
      font: img.arial24, x: 60, y: 40, color: img.ColorRgb8(20, 20, 20));
  img.drawString(page, 'Name: Mohamed Sameh    Age: 28    Gender: M',
      font: img.arial24, x: 60, y: 110, color: img.ColorRgb8(20, 20, 20));
  img.drawString(page, 'Height: 175cm    ID: 201000000000',
      font: img.arial24, x: 60, y: 160, color: img.ColorRgb8(20, 20, 20));
  img.drawString(page, 'Weight: 82.4kg    SMM: 34.1kg',
      font: img.arial24, x: 60, y: 320, color: img.ColorRgb8(20, 20, 20));
  img.drawString(page, 'Body Fat Mass: 18.2kg    PBF: 22.1%',
      font: img.arial24, x: 60, y: 370, color: img.ColorRgb8(20, 20, 20));
  img.drawString(page, 'BMI: 26.9    BMR: 1712kcal',
      font: img.arial24, x: 60, y: 420, color: img.ColorRgb8(20, 20, 20));
  img.drawString(page, 'Visceral Fat Level: 9    InBody Score: 74',
      font: img.arial24, x: 60, y: 470, color: img.ColorRgb8(20, 20, 20));
  return page;
}

/// What the phone's own recogniser reports: the two printed header lines, and
/// nothing about the numbers.
List<TextRow> _rows() => <TextRow>[
      TextRow(<TextWord>[
        TextWord('Name:', TextBox(left: 60, top: 110, right: 130, bottom: 140)),
        TextWord('Mohamed', TextBox(left: 140, top: 110, right: 250, bottom: 140)),
        TextWord('Sameh', TextBox(left: 255, top: 110, right: 340, bottom: 140)),
        TextWord('Age:', TextBox(left: 420, top: 110, right: 480, bottom: 140)),
        TextWord('28', TextBox(left: 490, top: 110, right: 520, bottom: 140)),
      ]),
      TextRow(<TextWord>[
        TextWord('Height:', TextBox(left: 60, top: 160, right: 150, bottom: 190)),
        TextWord('175cm', TextBox(left: 160, top: 160, right: 240, bottom: 190)),
        TextWord('ID:', TextBox(left: 380, top: 160, right: 420, bottom: 190)),
        TextWord('201000000000',
            TextBox(left: 430, top: 160, right: 620, bottom: 190)),
      ]),
    ];

void main() {
  test('the picture before and after the block is cut', () async {
    final Uint8List before = Uint8List.fromList(img.encodePng(_sheet(), level: 1));
    final Uint8List? after = await const PersonalHeader().forSending(
      before,
      (Uint8List picture) async {
        final img.Image seen = img.decodeImage(picture)!;
        // The header is on the page as photographed; the cut page has none.
        return seen.height >= 1500 ? _rows() : <TextRow>[];
      },
    );
    expect(after, isNotNull);
    Directory('/downloads/shots').createSync(recursive: true);
    File('/downloads/shots/personal-cut-before.png').writeAsBytesSync(before);
    File('/downloads/shots/personal-cut-after.png').writeAsBytesSync(after!);
    // ignore: avoid_print
    print('before ${img.decodeImage(before)!.height}px, '
        'after ${img.decodeImage(after)!.height}px');
  });
}

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/personal_header.dart';
import 'package:image/image.dart' as img;

TextRow _row(String text, double top, double bottom) => TextRow(<TextWord>[
      TextWord(
        text,
        TextBox(left: 20, top: top, right: 300, bottom: bottom),
      ),
    ]);

/// A sheet: a red band where the person's block is printed, green below it
/// where the numbers are.
Uint8List _sheet({int height = 1200, int headerBottom = 100}) {
  final img.Image image = img.Image(width: 600, height: height);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  for (int y = 0; y < height; y++) {
    final img.ColorRgb8 colour = y < headerBottom
        ? img.ColorRgb8(200, 0, 0)
        : img.ColorRgb8(0, 150, 0);
    for (int x = 0; x < image.width; x++) {
      image.setPixel(x, y, colour);
    }
  }
  return Uint8List.fromList(img.encodePng(image, level: 1));
}

void main() {
  const PersonalHeader header = PersonalHeader();

  test('a label in the top of the page sets the cut below it, with a margin', () {
    final int? y = PersonalHeader.cutBelow(
      <TextRow>[_row('Name', 40, 70), _row('Weight', 500, 530)],
      1200,
    );
    expect(y, isNotNull);
    expect(y! >= 70, isTrue);
    expect(y <= 120, isTrue);
  });

  test('a label further down is part of the table, not the person', () {
    expect(
      PersonalHeader.cutBelow(<TextRow>[_row('Height', 700, 730)], 1200),
      isNull,
    );
  });

  test('"percentage" is not an age', () {
    expect(PersonalHeader.isHeaderWord('Percentage'), isFalse);
    expect(PersonalHeader.isHeaderWord('Age'), isTrue);
    expect(PersonalHeader.isHeaderWord('Name:'), isTrue);
  });

  test('an Arabic label counts too', () {
    expect(
      PersonalHeader.cutBelow(<TextRow>[_row('الاسم', 30, 60)], 1200),
      isNotNull,
    );
  });

  test('a cut that would leave a sliver is refused', () {
    expect(PersonalHeader.cutAt(_sheet(), 1000), isNull);
  });

  test('the picture that would be sent starts at the numbers', () async {
    final Uint8List sheet = _sheet();
    final Uint8List? sent = await header.forSending(
      sheet,
      (Uint8List picture) async {
        // The header is on the page as it was photographed; the cut picture
        // has none, which is what the second read is for.
        final img.Image seen = img.decodeImage(picture)!;
        return seen.height >= 1200
            ? <TextRow>[_row('Name', 20, 60), _row('Height', 60, 100)]
            : <TextRow>[];
      },
    );
    expect(sent, isNotNull);
    final img.Image out = img.decodeImage(sent!)!;
    expect(out.height, lessThan(1200));
    // The first line of what would be sent is the numbers band, not the red
    // band the name was printed on.
    final img.Pixel first = out.getPixel(10, 0);
    expect(first.g, greaterThan(first.r));
  });

  test('no label found means no picture is sent at all', () async {
    final Uint8List? sent = await header.forSending(
      _sheet(),
      (Uint8List picture) async => <TextRow>[],
    );
    expect(sent, isNull);
  });

  test('a label at the bottom of the page means no picture is sent', () async {
    final Uint8List? sent = await header.forSending(
      _sheet(),
      (Uint8List picture) async => <TextRow>[_row('Name', 1150, 1190)],
    );
    expect(sent, isNull);
  });

  test('a second read that still sees a label cuts again, and three strikes stop it', () async {
    int reads = 0;
    final Uint8List? sent = await header.forSending(_sheet(), (Uint8List picture) async {
      reads++;
      // Always claims a label at the top: a reader that never stops finding
      // one must end in "do not send", not in a loop.
      return <TextRow>[_row('Name', 10, 40)];
    });
    expect(sent, isNull);
    expect(reads, greaterThan(1));
  });
}

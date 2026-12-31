// The picture is decoded at a bounded width, not after.
//
// A full-resolution capture is the largest thing the read path holds, and a
// phone that runs out of memory closes the app instead of returning an error.
// These tests prove the bound is applied by the decoder, that a narrow picture
// is left alone, and that a picture the bound cannot handle is passed through
// rather than thrown away.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/image_size.dart';
import 'package:gym_reach/data/inbody/picture_bound.dart';
import 'package:image/image.dart' as img;

Uint8List _png(int width, int height) {
  final img.Image image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(240, 240, 240));
  // A line of ink, so the encoder cannot collapse the picture to nothing.
  img.drawLine(image,
      x1: 10, y1: height ~/ 2, x2: width - 10, y2: height ~/ 2,
      color: img.ColorRgb8(0, 0, 0));
  return Uint8List.fromList(img.encodePng(image, level: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a wide capture is decoded at the bound, and stays readable', () async {
    final Uint8List wide = _png(2600, 1950);
    expect(imageSizeOf(wide).width, 2600);

    final Uint8List bounded = await boundPicture(wide);

    final ({int width, int height}) size = imageSizeOf(bounded);
    expect(size.width, pictureMaxWidth);
    // The proportions are kept: the bound narrows the picture, it does not
    // squash it.
    expect(size.height, closeTo(1950 * pictureMaxWidth / 2600, 2));
  });

  test('a picture already narrow keeps its own pixels', () async {
    final Uint8List narrow = _png(900, 1200);

    final Uint8List bounded = await boundPicture(narrow);

    expect(identical(bounded, narrow), isTrue);
    expect(imageSizeOf(bounded).width, 900);
  });

  test('a picture that is not a picture is passed through, not lost', () async {
    final Uint8List junk = Uint8List.fromList(<int>[1, 2, 3, 4, 5]);

    final Uint8List bounded = await boundPicture(junk);

    expect(bounded, junk);
  });
}

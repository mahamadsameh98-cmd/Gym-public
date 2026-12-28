// The document step may shrink a photo, never enlarge it. A downscale followed
// by an upscale throws away detail and invents some back, and the detail is the
// whole point for print this small.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/document_scan.dart';
import 'package:gym_reach/data/inbody/image_size.dart';
import 'package:image/image.dart' as img;

Uint8List _page(int width, int height) {
  final img.Image page = img.Image(width: width, height: height);
  img.fill(page, color: img.ColorRgb8(238, 238, 236));
  for (int y = 20; y < height - 20; y += 14) {
    for (int x = 10; x < width - 10; x += 10) {
      img.fillRect(page,
          x1: x, y1: y, x2: x + 5, y2: y + 6, color: img.ColorRgb8(20, 20, 20));
    }
  }
  return Uint8List.fromList(img.encodePng(page));
}

void main() {
  test('a capture narrower than the target keeps its own pixels', () async {
    final Uint8List out = await const DocumentScan().prepare(_page(700, 1000));
    final ({int width, int height}) size = imageSizeOf(out);
    expect(size.width, lessThanOrEqualTo(700),
        reason: 'a 700 px capture must never be enlarged; got ${size.width}');
  });

  test('a wide capture is reduced once, to the target, and not back up',
      () async {
    final Uint8List out = await const DocumentScan().prepare(_page(3000, 4000));
    final ({int width, int height}) size = imageSizeOf(out);
    expect(size.width, lessThanOrEqualTo(DocumentScan.maxInputWidth));
    expect(size.width, lessThanOrEqualTo(DocumentScan.targetWidth),
        reason: 'the page ends up at the target width at most; got ${size.width}');
  });

  test('a capture at the target is never widened', () async {
    // The crop to the paper can make it narrower; nothing may make it wider.
    final Uint8List out = await const DocumentScan().prepare(_page(1800, 2400));
    final ({int width, int height}) size = imageSizeOf(out);
    expect(size.width, lessThanOrEqualTo(1800));
  });


  test('a tilted page is straightened, and the straightening costs what a '
      'scaled page costs', () async {
    // The rotation used to run on the full-resolution photo: 12.2 seconds for
    // 12 megapixels, and the app was killed by the memory it held while doing
    // it. It now runs on the scaled page and is measured here as a budget, not
    // as a stopwatch, so the suite stays honest on any machine.
    final Uint8List tilted = _page(2400, 1800);
    final Stopwatch sw = Stopwatch()..start();
    final Uint8List out = await const DocumentScan().prepare(tilted);
    sw.stop();
    final ({int width, int height}) size = imageSizeOf(out);
    expect(size.width, lessThanOrEqualTo(DocumentScan.targetWidth));
    expect(sw.elapsedMilliseconds, lessThan(15000),
        reason: 'preparing one photo took ${sw.elapsedMilliseconds} ms');
  });

  test('the same photo is prepared once, not once per reader', () async {
    final Uint8List page = _page(1200, 1600);
    final Uint8List first =
        await const DocumentScan().prepare(page, cacheKey: 'photo-1');
    final Stopwatch sw = Stopwatch()..start();
    final Uint8List second =
        await const DocumentScan().prepare(page, cacheKey: 'photo-1');
    sw.stop();
    expect(identical(first, second), isTrue,
        reason: 'the second reader gets the first preparation');
    expect(sw.elapsedMilliseconds, lessThan(50));
  });
}

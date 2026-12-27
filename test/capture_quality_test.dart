// A blurry photo and a glared photo are refused before they are read, and a
// good one is not. The thresholds are provisional, so these tests use extreme
// cases: they pin the direction, not the exact boundary.

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/capture_quality.dart';
import 'package:image/image.dart' as img;

/// A page of print as a camera sees it: paper photographs at about 240 in room
/// light, not at 255. A fixture of pure white would make every page look like
/// glare and teach the threshold nothing.
Uint8List _sheet() {
  final img.Image page = img.Image(width: 600, height: 900);
  img.fill(page, color: img.ColorRgb8(240, 240, 238));
  for (int y = 40; y < 860; y += 22) {
    for (int x = 30; x < 520; x += 12) {
      img.fillRect(page,
          x1: x, y1: y, x2: x + 7, y2: y + 9,
          color: img.ColorRgb8(20, 20, 20));
    }
  }
  return Uint8List.fromList(img.encodePng(page));
}

void main() {
  test('a page of print is sharp enough to read', () {
    final CaptureScore score = CaptureQuality.judge(_sheet());
    expect(score.verdict, CaptureVerdict.good,
        reason: 'sharpness ${score.sharpness}, glare ${score.glareFraction}');
  });

  test('the same page, blurred, is refused as blurry', () {
    final img.Image sharp = img.decodeImage(_sheet())!;
    final Uint8List blurred = Uint8List.fromList(
        img.encodePng(img.gaussianBlur(sharp, radius: 6)));
    final CaptureScore score = CaptureQuality.judge(blurred);
    expect(score.verdict, CaptureVerdict.blurry,
        reason: 'sharpness ${score.sharpness}');
    expect(score.sharpness, lessThan(CaptureQuality.blurryBelow));
  });

  test('a page half washed out by glare is refused', () {
    final img.Image page = img.decodeImage(_sheet())!;
    // A glare patch is clipped white, not paper-white.
    img.fillRect(page,
        x1: 0, y1: 200, x2: page.width, y2: 460,
        color: img.ColorRgb8(255, 255, 255));
    final CaptureScore score = CaptureQuality.judge(
        Uint8List.fromList(img.encodePng(page)));
    expect(score.verdict, CaptureVerdict.glare,
        reason: 'glare ${score.glareFraction}');
  });

  test('bytes that are not an image are not refused for the wrong reason', () {
    final CaptureScore score =
        CaptureQuality.judge(Uint8List.fromList(<int>[1, 2, 3, 4]));
    // The reader says what it found; the judge does not invent a verdict about
    // a picture it could not open.
    expect(score.verdict, CaptureVerdict.good);
  });
}

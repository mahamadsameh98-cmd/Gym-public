import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// What the camera handed us, judged before anything is read.
///
/// A blurry photo and a photo with a glare across the numbers both read as
/// "nothing found" after the recogniser has run, and the member is told his
/// report is unclear long after the moment he could have fixed it. Judging the
/// picture first costs one pass over a small bitmap and lets the app ask for a
/// better one while the sheet is still in his hand.
///
/// This never blocks him: the verdict is a question with a way past it, not a
/// gate. A man with one working hand and a bad camera can still type the
/// numbers.
enum CaptureVerdict {
  /// Sharp enough and no glare across the page.
  good,

  /// The print is soft: the camera moved, or it was too close to focus.
  blurry,

  /// A bright patch is washing out part of the page.
  glare,
}

/// How a photo scored, with the numbers that decided it.
///
/// The numbers are kept so a verdict can be argued with: a threshold that
/// refuses a photo the member knows is fine is a bug, and it cannot be found
/// without the measurement that produced it.
class CaptureScore {
  const CaptureScore({
    required this.verdict,
    required this.sharpness,
    required this.glareFraction,
    required this.width,
    required this.height,
  });

  final CaptureVerdict verdict;

  /// Variance of the Laplacian over the page, on a 0-255 grey copy. Higher is
  /// sharper; print is edges, and a soft photo has none.
  final double sharpness;

  /// The share of the page that is near-white, which is what a glare spot and
  /// a blown-out window both look like.
  final double glareFraction;

  final int width;
  final int height;

  bool get isGood => verdict == CaptureVerdict.good;
}

/// Judges a photo of a sheet.
///
/// Both measurements are made on a downscaled grey copy: the question is about
/// the whole page, and a full-resolution pass costs more than it can tell us.
abstract final class CaptureQuality {
  /// Below this the print is not resolved.
  ///
  /// Measured, not guessed: a photo of a sheet that reads well scores about
  /// 1,700, a sharp synthetic page about 13,000, and the same page blurred by
  /// a moving hand about 70. The line sits at 300 so a real photo has an order
  /// of magnitude of room and a blurred one cannot slip through.
  static const double blurryBelow = 300;

  /// Above this share of the page is clipped white, which is what a glare spot
  /// looks like. Clipped, not merely bright: paper photographs at 235-245 in
  /// room light and a glare patch sits at the ceiling of the range, so the line
  /// is drawn at 252 rather than anywhere in the paper's own tones.
  static const double glareAbove = 0.10;

  /// A pixel at or above this is clipped, not paper.
  static const int clippedAt = 252;

  /// The width the copy is reduced to before either measurement.
  static const int sampleWidth = 480;

  static CaptureScore judge(Uint8List bytes) {
    img.Image? source = img.decodeImage(bytes);
    if (source == null) {
      // A photo that cannot be decoded is not a photo we can judge; the reader
      // will fail on it in its own words.
      return const CaptureScore(
        verdict: CaptureVerdict.good,
        sharpness: 0,
        glareFraction: 0,
        width: 0,
        height: 0,
      );
    }
    if (source.width > sampleWidth) {
      source = img.copyResize(source,
          width: sampleWidth, interpolation: img.Interpolation.average);
    }
    final img.Image grey = img.grayscale(source);
    final int w = grey.width;
    final int h = grey.height;
    if (w < 3 || h < 3) {
      return CaptureScore(
        verdict: CaptureVerdict.good,
        sharpness: 0,
        glareFraction: 0,
        width: w,
        height: h,
      );
    }

    double sum = 0;
    double sumSquares = 0;
    int count = 0;
    int bright = 0;
    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        final num centre = grey.getPixel(x, y).r;
        final num left = grey.getPixel(x - 1, y).r;
        final num right = grey.getPixel(x + 1, y).r;
        final num up = grey.getPixel(x, y - 1).r;
        final num down = grey.getPixel(x, y + 1).r;
        // The four-neighbour Laplacian: zero on flat paper, large on an edge.
        final double lap =
            (left + right + up + down - 4 * centre).toDouble();
        sum += lap;
        sumSquares += lap * lap;
        count++;
        if (centre >= clippedAt) {
          bright++;
        }
      }
    }
    final double mean = sum / count;
    final double variance = math.max(0, sumSquares / count - mean * mean);
    final double glare = bright / count;

    final CaptureVerdict verdict = glare > glareAbove
        ? CaptureVerdict.glare
        : (variance < blurryBelow ? CaptureVerdict.blurry : CaptureVerdict.good);
    return CaptureScore(
      verdict: verdict,
      sharpness: variance,
      glareFraction: glare,
      width: grey.width,
      height: grey.height,
    );
  }
}

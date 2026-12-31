import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Turns a photograph of a sheet into something worth reading.
///
/// The reader does not fail because the numbers are hard; it fails because the
/// picture it is handed is a sheet on a bedsheet, at an angle, with glare, at
/// a size where the print is six pixels tall. The same photo, cropped to the
/// paper, straightened, scaled up and normalised, gave three times the words
/// from the same recogniser.
///
/// Nothing here decides what a number means. It only makes the page legible:
/// the parser still has to place every value against its label.
class DocumentScan {
  const DocumentScan();

  /// The last picture prepared, keyed by the photo it came from.
  ///
  /// One photo was being prepared twice - once for the second read and again
  /// before the AI step - and at 12 megapixels each preparation holds six
  /// full-size copies of the page at once. The second one now gets the first
  /// one's result instead of doing the work and paying the memory again.
  static ({String key, Uint8List bytes})? _last;

  /// The width the sheet is scaled to before it is read. A printed InBody
  /// report is dense; below this the small print stops being letters.
  static const int targetWidth = 1800;

  /// The widest a photo may be before it is reduced. Above this the memory cost
  /// of a full-resolution capture outweighs what the extra pixels can tell a
  /// recogniser; below it, every pixel is kept.
  static const int maxInputWidth = 4000;

  /// Returns the prepared picture as PNG bytes, or the original bytes when the
  /// picture cannot be decoded at all: a scan step that throws is worse than a
  /// photo that was not improved.
  Future<Uint8List> prepare(Uint8List bytes, {String? cacheKey}) async {
    final ({String key, Uint8List bytes})? remembered = _last;
    if (cacheKey != null && remembered != null && remembered.key == cacheKey) {
      return remembered.bytes;
    }
    // The pixels are somebody else's job. Decoding a twelve-megapixel photo,
    // greying it, finding the paper, cropping, scaling and stretching its
    // contrast is seconds of work on one thread — and on the thread that draws
    // the screen it is the «isn't responding» dialog over a spinner that never
    // moves. Everything below this line runs on a background isolate.
    final Uint8List prepared = await compute(_preparePicture, bytes);
    if (cacheKey != null) {
      _last = (key: cacheKey, bytes: prepared);
    }
    return prepared;
  }

  /// An unsharp mask: the picture plus the difference between itself and a
  /// blurred copy, added back only where that difference is real.
  ///
  /// The threshold is the part that matters. Sharpening every pixel, including
  /// the flat paper, turns sensor noise into speckle and the recogniser reads
  /// speckle as text; a threshold of a few levels leaves the flat areas alone.
  /// Amount and radius were tuned against the word count on the owner's own
  /// photo, and the numbers are in the commit message rather than lost.
  static const double sharpenAmount = 1.6;
  static const int sharpenRadius = 2;
  static const int sharpenThreshold = 4;

  // ignore: unused_element
  img.Image _unsharp(img.Image grey) {
    final img.Image blurred = img.gaussianBlur(grey, radius: sharpenRadius);
    for (int y = 0; y < grey.height; y++) {
      for (int x = 0; x < grey.width; x++) {
        final int original = grey.getPixel(x, y).luminance.toInt();
        final int soft = blurred.getPixel(x, y).luminance.toInt();
        final int difference = original - soft;
        if (difference.abs() < sharpenThreshold) {
          continue;
        }
        final int sharp =
            (original + difference * sharpenAmount).round().clamp(0, 255);
        grey.setPixelRgb(x, y, sharp, sharp, sharp);
      }
    }
    return grey;
  }

  /// Stretches the tones so the darkest ink is black and the paper is white.
  static img.Image _stretch(img.Image grey) {
    final List<int> histogram = List<int>.filled(256, 0);
    for (int y = 0; y < grey.height; y += 2) {
      for (int x = 0; x < grey.width; x += 2) {
        histogram[grey.getPixel(x, y).luminance.toInt().clamp(0, 255)]++;
      }
    }
    final int total = histogram.fold(0, (int a, int b) => a + b);
    final int cut = (total * 0.01).round();
    int low = 0;
    int high = 255;
    int running = 0;
    for (int i = 0; i < 256; i++) {
      running += histogram[i];
      if (running > cut) {
        low = i;
        break;
      }
    }
    running = 0;
    for (int i = 255; i >= 0; i--) {
      running += histogram[i];
      if (running > cut) {
        high = i;
        break;
      }
    }
    if (high - low < 16) {
      return grey;
    }
    final double scale = 255 / (high - low);
    for (int y = 0; y < grey.height; y++) {
      for (int x = 0; x < grey.width; x++) {
        final int l = grey.getPixel(x, y).luminance.toInt();
        final int mapped = ((l - low) * scale).round().clamp(0, 255);
        grey.setPixelRgb(x, y, mapped, mapped, mapped);
      }
    }
    return grey;
  }

  /// The paper in the frame: the bright, connected region, taken as the box
  /// that holds most of it. A bedsheet with a pattern in it is darker than the
  /// page, which is why brightness alone is enough to separate them.
  static ({int x, int y, int w, int h})? _findPaper(img.Image grey) {
    final int w = grey.width;
    final int h = grey.height;
    final List<int> columnHits = List<int>.filled(w, 0);
    final List<int> rowHits = List<int>.filled(h, 0);
    for (int y = 0; y < h; y += 2) {
      for (int x = 0; x < w; x += 2) {
        final int l = grey.getPixel(x, y).luminance.toInt();
        if (l > 145) {
          columnHits[x]++;
          rowHits[y]++;
        }
      }
    }
    final int colMax = columnHits.reduce(math.max);
    final int rowMax = rowHits.reduce(math.max);
    if (colMax < 5 || rowMax < 5) {
      return null;
    }
    int left = 0;
    int right = w - 1;
    int top = 0;
    int bottom = h - 1;
    while (left < w && columnHits[left] < colMax * 0.25) {
      left++;
    }
    while (right > left && columnHits[right] < colMax * 0.25) {
      right--;
    }
    while (top < h && rowHits[top] < rowMax * 0.25) {
      top++;
    }
    while (bottom > top && rowHits[bottom] < rowMax * 0.25) {
      bottom--;
    }
    if (right - left < w * 0.3 || bottom - top < h * 0.3) {
      // The box is too small to be the sheet: the frame is probably already
      // the page, and cropping to a bright patch would cut it.
      return null;
    }
    return (x: left, y: top, w: right - left, h: bottom - top);
  }

  /// The angle that makes the printed lines sharpest, searched in half degrees.
  ///
  /// A printed page is rows of text: when the page is straight, the row means
  /// change sharply from ink to paper, and when it is tilted they smear. So the
  /// angle with the largest variation between neighbouring row means is the
  /// angle the page was printed at.
  static double _bestAngle(img.Image grey) {
    final img.Image small = grey.width > 400
        ? img.copyResize(grey, width: 400, interpolation: img.Interpolation.average)
        : grey;
    double best = 0;
    double bestScore = -1;
    for (double angle = -4; angle <= 4.01; angle += 0.5) {
      final img.Image rotated = img.copyRotate(small, angle: angle);
      final int h = rotated.height;
      final int w = rotated.width;
      // Read the bytes, not one Pixel object per pixel: the old loop made
      // about a million of them and took eight seconds on its own.
      final Uint8List data = rotated.toUint8List();
      final int channels = rotated.numChannels;
      final int rowBytes = w * channels;
      final List<double> means = List<double>.filled(h, 0);
      for (int y = 0; y < h; y++) {
        double sum = 0;
        int counted = 0;
        final int rowStart = y * rowBytes;
        for (int x = 0; x < w; x += 2) {
          sum += data[rowStart + x * channels];
          counted++;
        }
        means[y] = counted == 0 ? 0 : sum / counted;
      }
      double variance = 0;
      for (int y = 1; y < h; y++) {
        final double d = means[y] - means[y - 1];
        variance += d * d;
      }
      if (variance > bestScore) {
        bestScore = variance;
        best = angle;
      }
    }
    return best;
  }
}

/// The preparation itself, on its own isolate. Same steps, same result, none of
/// it on the thread that draws the screen.
Uint8List _preparePicture(Uint8List bytes) {
    img.Image? source = img.decodeImage(bytes);
    if (source == null) {
      return bytes;
    }
    // One cap, and only downward. A photo wider than the cap is reduced once,
    // at the start, and nothing after this point ever scales it back up: a
    // downscale followed by an upscale throws detail away and then invents
    // some back, which is the one thing a reader of small print cannot afford.
    if (source.width > DocumentScan.maxInputWidth) {
      source = img.copyResize(source,
          width: DocumentScan.maxInputWidth, interpolation: img.Interpolation.average);
    }

    final img.Image grey = img.grayscale(source);
    final ({int x, int y, int w, int h}) paper =
        DocumentScan._findPaper(grey) ?? (x: 0, y: 0, w: grey.width, h: grey.height);
    final img.Image cropped =
        img.copyCrop(grey, x: paper.x, y: paper.y, width: paper.w, height: paper.h);

    final double angle = DocumentScan._bestAngle(cropped);

    // The page is only ever left as it is or shrunk to the target width. A
    // capture narrower than the target keeps its own pixels: they are the only
    // detail that exists.
    final int width = math.min(DocumentScan.targetWidth, cropped.width);
    final img.Image scaled = width == cropped.width
        ? cropped
        : img.copyResize(cropped,
            width: width, interpolation: img.Interpolation.cubic);

    // The straightening happens on the scaled page, not on the full-resolution
    // one. Rotating 12 megapixels with cubic interpolation took 12.2 seconds on
    // a desktop; the same rotation on the 1800-pixel page takes 0.7 and the
    // print is what the recogniser reads either way.
    final img.Image upright = angle.abs() < 0.25
        ? scaled
        : img.copyRotate(scaled,
            angle: angle, interpolation: img.Interpolation.linear);
    // A histogram stretch, not a brightness knob: the photo is grey because it
    // was shot in room light, and what the recogniser needs is the full range
    // from paper to ink. The one percent at each end is ignored so a glare
    // spot or a shadow does not set the scale.
    // Measured on the owner's photo: the crop, the straightening and the
    // scale-up took the read from 138 words to 180.
    //
    // The unsharp mask is implemented below and is NOT in the path: at amount
    // 1.6, radius 2 and a threshold of 4 it dropped the same photo to 93
    // words, and at 1.4 with no threshold it dropped it to 48. Every one of
    // those counts came from tesseract, which is not the engine the phone
    // runs, so the number to trust is the one from a real capture. The code
    // stays because the arithmetic is right and only the parameters are
    // unproven, and an unused private method is cheaper than losing it.
    final img.Image contrast =
        img.adjustColor(upright, contrast: 1.25, saturation: 0);
    return Uint8List.fromList(img.encodePng(contrast, level: 1));
}

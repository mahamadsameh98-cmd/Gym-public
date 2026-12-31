import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'image_size.dart';

/// The widest a captured page is decoded at, before anything else touches it.
///
/// A 12-megapixel capture is 48 MB of pixels before the reader makes a grey
/// copy and a cropped copy of it, and a phone that runs out of memory closes
/// the app instead of returning an error. This width is where the small print
/// of a printed sheet is still letters; everything above it is detail the
/// recogniser never reads and the phone pays for in memory.
const int pictureMaxWidth = 2000;

/// [bytes] decoded at [maxWidth], as PNG.
///
/// The bound is applied by the decoder, not after it: decoding the full picture
/// and then resizing it would allocate exactly the memory this exists to save.
/// A picture that is already narrow, or that cannot be measured or decoded, is
/// returned untouched — a bound that throws is worse than a photo that was not
/// reduced.
Future<Uint8List> boundPicture(Uint8List bytes, {int maxWidth = pictureMaxWidth}) async {
  try {
    final ({int width, int height}) size = imageSizeOf(bytes);
    if (size.width <= maxWidth) {
      return bytes;
    }
    final ui.Codec codec =
        await ui.instantiateImageCodec(bytes, targetWidth: maxWidth);
    final ui.FrameInfo frame = await codec.getNextFrame();
    final ByteData? png =
        await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (png == null) {
      return bytes;
    }
    return png.buffer.asUint8List();
  } catch (e) {
    debugPrint('InBody picture bound skipped: $e');
    return bytes;
  }
}

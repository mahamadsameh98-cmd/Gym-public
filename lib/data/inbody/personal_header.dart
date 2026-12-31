import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'image_size.dart';
import 'inbody_parser.dart';

/// The top of a printed InBody sheet: what the sheet says about the person,
/// which is not what the numbers reader needs and not something the member
/// agreed to send.
///
/// A report prints the member's name, age, sex, height and often an ID above
/// the table it measured. The picture that goes to the model is the page, so
/// that block would go with it. This finds the block by the words that label
/// it, cuts everything above the last of them, and then reads the cut picture
/// again to check that nothing personal is left. When it cannot find the block,
/// or the cut would take the numbers with it, there is no picture to send: the
/// member keeps the on-device read and types what is missing.
class PersonalHeader {
  const PersonalHeader();

  /// Words that label the block about the person. Exact words, not
  /// substrings: "age" inside "percentage" is a measurement, not a person.
  static const Set<String> latin = <String>{
    'name', 'age', 'sex', 'gender', 'height', 'id', 'member', 'patient',
    'dob', 'birth', 'tel', 'phone', 'code',
  };

  static const Set<String> arabic = <String>{
    'الاسم', 'اسم', 'السن', 'العمر', 'الجنس', 'الطول', 'رقم', 'كود',
  };

  /// How far down the page the block may start. A sheet prints it at the top;
  /// a label further down is part of the table and must not cut the numbers.
  static const double band = 0.4;

  /// How much of the picture must survive the cut. A cut that leaves a sliver
  /// is a cut that deleted the report.
  static const double keepAtLeast = 0.3;

  /// One line's worth below the last label, because a value often sits under
  /// its label rather than beside it. The line height is measured from the
  /// labels that were found, not assumed from the page.
  static const double marginShare = 0.005;

  static bool isHeaderWord(String word) {
    final String clean = word
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\u0600-\u06FF]'), '');
    if (clean.isEmpty) {
      return false;
    }
    return latin.contains(clean) || arabic.contains(clean);
  }

  /// The y below which the picture holds no label about the person, or null
  /// when no such label was found in the top of the page.
  static int? cutBelow(List<TextRow> rows, int imageHeight) {
    if (imageHeight <= 0) {
      return null;
    }
    final double limit = imageHeight * band;
    int? bottom;
    double line = 0;
    for (final TextRow row in rows) {
      for (final TextWord word in row.words) {
        if (!isHeaderWord(word.text)) {
          continue;
        }
        if (word.box.top > limit) {
          continue;
        }
        final double lower = word.box.bottom;
        bottom = bottom == null ? lower.round() : math.max(bottom, lower.round());
        line = math.max(line, word.box.bottom - word.box.top);
      }
    }
    if (bottom == null) {
      return null;
    }
    // A line of the same size again, so a value printed under its label goes
    // with the label; and a sliver of the page, so a tight crop does not sit on
    // the ink.
    final int margin = math.max(
      line.round(),
      (imageHeight * marginShare).round(),
    );
    return math.min(imageHeight - 1, bottom + margin);
  }

  /// The picture from [y] down, or null when that would leave too little of it.
  static Uint8List? cutAt(Uint8List png, int y) {
    final img.Image? image = img.decodeImage(png);
    if (image == null || y <= 0) {
      return null;
    }
    final int keep = image.height - y;
    if (keep < image.height * keepAtLeast) {
      return null;
    }
    final img.Image out = img.copyCrop(
      image,
      x: 0,
      y: y,
      width: image.width,
      height: keep,
    );
    return Uint8List.fromList(img.encodePng(out, level: 1));
  }

  /// The bytes to send: the page with the block about the person cut away.
  ///
  /// [rowsOf] reads a picture and returns where its words sat; it is the same
  /// recogniser the phone already runs, handed the exact bytes that would be
  /// sent, so the check is about the picture that leaves and not about a
  /// different one. Null means do not send: either no block was found in the
  /// first place, or three cuts still left one, and a promise that the name is
  /// not in the picture has to be true or not made.
  Future<Uint8List?> forSending(
    Uint8List prepared,
    Future<List<TextRow>> Function(Uint8List picture) rowsOf,
  ) async {
    Uint8List current = prepared;
    bool cutOnce = false;
    for (int attempt = 0; attempt < 3; attempt++) {
      // The height from the header, not from a decode: the picture is about to
      // be decoded anyway, inside the cut, and decoding it here as well put two
      // full-size copies of a twelve-megapixel page on the thread that draws
      // the screen.
      final int height = imageSizeOf(current).height;
      if (height <= 0) {
        return null;
      }
      final int? y = cutBelow(await rowsOf(current), height);
      if (y == null) {
        // Nothing personal found: sendable only if a cut already happened,
        // otherwise the block was never located and this picture stays here.
        return cutOnce ? current : null;
      }
      // The cut is pixels, and pixels do not belong on the UI thread.
      final Uint8List? next = await compute(_cutAt, (current, y));
      if (next == null) {
        return null;
      }
      current = next;
      cutOnce = true;
    }
    return null;
  }
}

/// [PersonalHeader.cutAt] on a background isolate: same cut, off the thread
/// that draws the screen.
Uint8List? _cutAt((Uint8List, int) request) =>
    PersonalHeader.cutAt(request.$1, request.$2);

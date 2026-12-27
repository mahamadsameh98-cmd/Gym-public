import 'dart:typed_data';

/// The pixel size of a photo, read from its own header.
///
/// The header is enough: PNG and JPEG both carry the size near the front, and
/// decoding the picture just to learn how big it is costs memory and can hang
/// a flow that is only trying to record a number. A format this does not know
/// comes back as zero by zero, which the caller prints as unknown rather than
/// as a size.
({int width, int height}) imageSizeOf(Uint8List bytes) {
  if (bytes.length > 24 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47) {
    final ByteData data = ByteData.sublistView(bytes);
    return (
      width: data.getUint32(16, Endian.big),
      height: data.getUint32(20, Endian.big),
    );
  }
  if (bytes.length > 4 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
    int i = 2;
    while (i + 9 < bytes.length) {
      if (bytes[i] != 0xFF) {
        i++;
        continue;
      }
      final int marker = bytes[i + 1];
      final int length = (bytes[i + 2] << 8) | bytes[i + 3];
      // Every SOFn marker carries the size; the others are skipped by length.
      final bool isFrame = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (isFrame) {
        final int height = (bytes[i + 5] << 8) | bytes[i + 6];
        final int width = (bytes[i + 7] << 8) | bytes[i + 8];
        return (width: width, height: height);
      }
      i += 2 + (length <= 0 ? 1 : length);
    }
  }
  return (width: 0, height: 0);
}

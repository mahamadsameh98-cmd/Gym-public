// Runs the app's own document step on the synthetic sheet and writes the result
// where it can be looked at and read by an OCR pass outside the app. A real
// member's report is never a fixture.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/document_scan.dart';

void main() {
  test('the document step on the synthetic sheet', () async {
    final File photo = File('test/fixtures/inbody-synthetic-sheet.png');
    if (!photo.existsSync()) {
      // ignore: avoid_print
      print('SKIP no photo');
      return;
    }
    final Uint8List original = photo.readAsBytesSync();
    final Stopwatch watch = Stopwatch()..start();
    final Uint8List prepared = await const DocumentScan().prepare(original);
    watch.stop();
    // Written somewhere that exists on any machine. It used to write to
    // /downloads, which is a path on one developer's box: on a clean runner the
    // step threw before it could report what it did, and the suite went red for
    // a missing directory rather than for the scan.
    final Directory dir = Directory.systemTemp.createTempSync('scan-dart');
    final File out = File('${dir.path}/prepared-dart.png')
      ..writeAsBytesSync(prepared);
    // ignore: avoid_print
    print('SCAN in=${original.length} out=${prepared.length} ms=${watch.elapsedMilliseconds} path=${out.path}');
  }, timeout: const Timeout(Duration(minutes: 3)));
}

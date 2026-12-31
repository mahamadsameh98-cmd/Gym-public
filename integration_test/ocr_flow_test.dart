// The app on an Android device: it opens, and the reader that crashed in
// release reads a sheet.
//
// Between 2.5.6 and 2.5.11 the release build died on the first InBody read with
// NoClassDefFoundError for a class the text recogniser looks up by name. Every
// debug build and every unit test passed; eight builds went to a phone before
// the class was seen to be missing from the dex. This run asks the device
// itself: the app starts, and the on-device recogniser reads a printed sheet.
// A missing class fails the build here instead of the member in the gym.
//
// The sheet is drawn at run time, so no photo of a real report is in the repo.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/inbody_reader.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/theme_store.dart';
import 'package:integration_test/integration_test.dart';

Future<String> _syntheticSheet(Directory dir) async {
  const double width = 900;
  const double height = 520;
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  void line(String text, double y, double size) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: const Color(0xFF000000), fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(40, y));
  }

  line('InBody Test Sheet', 40, 34);
  line('Weight 72.4 kg', 120, 28);
  line('Skeletal Muscle Mass 33.1 kg', 180, 28);
  line('Body Fat Mass 18.2 kg', 240, 28);
  line('BMI 23.6', 300, 28);
  line('Percent Body Fat 25.1 %', 360, 28);
  line('Visceral Fat Level 7', 420, 28);

  final ui.Image image =
      await recorder.endRecording().toImage(width.toInt(), height.toInt());
  final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
  final File file = File('${dir.path}/sheet.png');
  await file.writeAsBytes(png!.buffer.asUint8List());
  return file.path;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the app opens on the device', (WidgetTester tester) async {
    // The app's own widget tree, not main(): main() also starts Firebase and
    // asks Play Integrity for an attestation, and on an emulator that ask has
    // nothing to attest to. This is the check that the app builds and draws on
    // Android; the Firebase path is the ads flow's job, against the emulators.
    await tester.pumpWidget(
      GymReachApp(themeStore: PrefsThemeStore(), startDark: false),
    );
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      if (tester.takeException() != null) {
        fail('the app threw while opening');
      }
    }
    expect(find.byType(WidgetsApp), findsOneWidget);
  });

  testWidgets('the on-device reader reads a printed sheet, with no network',
      (WidgetTester tester) async {
    final Directory dir = await Directory.systemTemp.createTemp('gymreach-ocr');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Already gone.
      }
    });

    final String path = await _syntheticSheet(dir);
    final InBodyReader reader = OnDeviceInBodyReader();
    addTearDown(reader.close);

    final InBodyRead read = await reader.read(path);
    // ignore: avoid_print
    print('OCR FLOW read: ${read.text.length} characters, '
        '${read.rows.length} rows');

    expect(read.text.trim(), isNotEmpty,
        reason: 'the recogniser returned nothing: the model or its classes are '
            'not in this build');
    expect(read.text.toLowerCase(), contains('inbody'));
    expect(read.text, contains('72.4'));
  });
}

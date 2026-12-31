// The model, from inside the app, on a device.
//
// Every unit test around the AI reader hands it an answer or an exception: none
// of them can open a socket to Google. So the one question that mattered on a
// real phone — does the request this app builds actually come back with
// numbers? — was never asked by a test. It is asked here.
//
// The sheet is drawn at run time, so no photo of a real report is in the repo.
// Google's own quota answer (429 / overloaded) is reported and does not fail
// the run: that is Google's side, and a build that goes red for it teaches
// everyone to ignore red. Any other refusal fails.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/firebase/firebase_options.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:integration_test/integration_test.dart';

Future<Uint8List> _sheet() async {
  const double width = 900;
  const double height = 760;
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

  line('InBody Test Sheet', 30, 34);
  line('Body Weight 72.4 kg', 110, 30);
  line('Skeletal Muscle Mass 33.1 kg', 170, 30);
  line('Body Fat Mass 18.2 kg', 230, 30);
  line('Percent Body Fat 25.1 %', 290, 30);
  line('Total Body Water 40.6 L', 350, 30);
  line('Visceral Fat Level 7', 410, 30);
  line('BMI 23.6', 470, 30);
  line('Height 175 cm', 530, 30);
  line('Age 28', 590, 30);
  line('Basal Metabolic Rate 1487 kcal', 650, 30);

  final ui.Image image =
      await recorder.endRecording().toImage(width.toInt(), height.toInt());
  final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
  return png!.buffer.asUint8List();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the model reads a printed sheet from inside the app',
      (WidgetTester tester) async {
    Object? error;
    String? raw;
    InBodyRead? read;

    await tester.runAsync(() async {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: FirebaseOptionsFor.apiKey,
            appId: FirebaseOptionsFor.androidAppId,
            messagingSenderId: FirebaseOptionsFor.projectNumber,
            projectId: FirebaseOptionsFor.projectId,
            storageBucket: FirebaseOptionsFor.storageBucket,
          ),
        );
      }
      final GeminiInBodyReader reader = GeminiInBodyReader(
        onFailure: (Object e) => error = e,
        onAnswer: (String answer) => raw = answer,
      );
      read = await reader.read(await _sheet());
    });

    final InBodyRead answer = read!;
    final String said = raw ?? '';
    debugPrint('AI raw answer: '
        '${said.length > 400 ? said.substring(0, 400) : said}');
    debugPrint('AI read: ${answer.values.length} of '
        '${InBodyField.values.length} fields; failure=${answer.failure.name}; '
        'error=$error');
    if (answer.values.isNotEmpty) {
      debugPrint('AI values: '
          '${answer.values.map((InBodyField f, InBodyValue v) => MapEntry(f.name, v.value))}');
      expect(answer.of(InBodyField.weight), closeTo(72.4, 0.2));
      return;
    }
    final String refused = '$error';
    final bool googleBusy = refused.contains('429') ||
        refused.contains('RESOURCE_EXHAUSTED') ||
        refused.toLowerCase().contains('overloaded') ||
        refused.toLowerCase().contains('quota');
    if (googleBusy) {
      debugPrint('AI INCONCLUSIVE: Google answered with a quota/overload '
          'error, not with a reading. The app sent the request; Google said '
          'try later.');
      return;
    }
    fail('the model was asked from inside the app and gave nothing this app '
        'could place: ${answer.failure.name} / $refused / raw=$said');
  });
}

// The camera step is a proposal: the read goes to the confirmation screen, and
// a photo that holds nothing readable still lets the member type the numbers.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_reader.dart';
import 'package:gym_reach/data/inbody/read_strategy.dart';
import 'package:image_picker/image_picker.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_capture_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The model, answering with the read the test built. The flow asks one
/// reader now: the phone's own recogniser is not a second opinion, it is a
/// source of numbers nobody checked.
class _AiReader implements InBodyAiReader {
  _AiReader(this.result);

  final InBodyRead result;

  @override
  Future<InBodyRead> read(Uint8List image) async => result;

  @override
  Future<void> close() async {}
}

class _FakeReader implements InBodyReader {
  _FakeReader(this.result);

  final InBodyRead result;
  int calls = 0;

  @override
  Future<InBodyRead> read(
    String imagePath, {
    void Function(ReadPass pass)? onPass,
  }) async {
    calls++;
    onPass?.call(ReadPass.raw);
    return result;
  }

  /// No words of its own: this fake has no recogniser, so the picture cannot
  /// be checked and is never sent.
  @override
  Future<List<TextRow>> rowsOf(Uint8List bytes) async => const <TextRow>[];

  @override
  Future<void> close() async {}
}

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a read opens the confirmation screen with its numbers',
      (WidgetTester tester) async {
    final Directory dir = Directory.systemTemp.createTempSync('inbody');
    final File photo = File('${dir.path}/report.png')
      ..writeAsBytesSync(<int>[137, 80, 78, 71]);

    final _FakeReader reader =
        _FakeReader(parseInBodyText('Body Weight 82.4 kg'));
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
    );

    await tester.pumpWidget(_app(InBodyCaptureScreen(
      api: api,
      memberId: 'GR-1',
      reader: reader,
      aiReader: _AiReader(reader.result),
      pictureForAi: (String path) async =>
          Uint8List.fromList(<int>[1, 2, 3]),
      initialPhotoPath: photo.path,
    )));
    await _settle(tester);

    // The button is only live once the photo is in hand.
    final AppButton readButton = tester.widget<AppButton>(
      find.byKey(const Key('inbody-read')),
    );
    expect(readButton.onPressed, isNotNull);
    readButton.onPressed!();
    await _settle(tester);
    // The picture leaves the phone only with his yes, so the question comes
    // first and the confirmation screen comes after it.
    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    expect(reader.calls, 0, reason: 'the model answered; the phone is not a second reader');
    expect(find.text('راجع الأرقام'), findsOneWidget);
    expect(find.text('82.4'), findsOneWidget);
  });

  testWidgets('a photo with nothing readable still lets him type the numbers',
      (WidgetTester tester) async {
    final _FakeReader reader =
        _FakeReader(const InBodyRead(values: <InBodyField, InBodyValue>{}));
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
    );

    await tester.pumpWidget(_app(InBodyCaptureScreen(
      api: api,
      memberId: 'GR-1',
      reader: reader,
      aiReader: _AiReader(reader.result),
      pictureForAi: (String path) async =>
          Uint8List.fromList(<int>[1, 2, 3]),
    )));
    await _settle(tester);

    await tester.ensureVisible(find.byKey(const Key('inbody-type-manually')));
    await tester.tap(find.byKey(const Key('inbody-type-manually')));
    await _settle(tester);

    expect(find.text('راجع الأرقام'), findsOneWidget);
    // A photo it got nothing out of still says so in words, and says what to
    // do about it: the form is his to fill, not a failure to argue with.
    expect(find.byKey(const Key('inbody-read-count')), findsOneWidget);
    expect(
      find.textContaining('مفيش أرقام اتقرت'),
      findsOneWidget,
    );
  });

  testWidgets('taking the photo reads it, without a second tap',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final Directory dir = Directory.systemTemp.createTempSync('inbody2');
    final File photo = File('${dir.path}/report.png')
      ..writeAsBytesSync(<int>[137, 80, 78, 71]);
    final _FakeReader reader =
        _FakeReader(parseInBodyText('Body Weight 82.4 kg'));
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
    );

    await tester.pumpWidget(_app(InBodyCaptureScreen(
      api: api,
      memberId: 'GR-1',
      reader: reader,
      aiReader: _AiReader(reader.result),
      pictureForAi: (String path) async =>
          Uint8List.fromList(<int>[1, 2, 3]),
      pickPhoto: (ImageSource _) async => photo.path,
    )));
    await _settle(tester);

    final AppButton camera = tester.widget<AppButton>(
      find.byKey(const Key('inbody-camera')),
    );
    expect(camera.onPressed, isNotNull);
    // Real file I/O does not run inside pump; runAsync lets the photo be read
    // off disk, which is what the screen does before it starts reading it.
    await tester.runAsync(() async {
      camera.onPressed!();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await _settle(tester);
    // The question about sending the picture comes first, then the numbers.
    for (int i = 0;
        i < 10 && find.byKey(const Key('ai-consent-accept')).evaluate().isEmpty;
        i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('ai-consent-accept')), findsOneWidget,
        reason: 'the picture leaves the phone only after he says yes');
    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    // The read was started inside runAsync, so its continuations live on the
    // real event loop: give them real time before pumping again.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await _settle(tester);

    // One tap on the camera, and the numbers are on the confirmation screen.
    // This is the fault he reported: the picture was taken and nothing moved.
    expect(reader.calls, 0, reason: 'the model answered; the phone is not a second reader');
    expect(find.text('راجع الأرقام'), findsOneWidget);
    expect(find.text('82.4'), findsOneWidget);
  });

  testWidgets('a refused camera says so and offers the settings page',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
    );

    await tester.pumpWidget(_app(InBodyCaptureScreen(
      api: api,
      memberId: 'GR-1',
      reader: _FakeReader(
          const InBodyRead(values: <InBodyField, InBodyValue>{})),
      pickPhoto: (ImageSource _) async =>
          throw PlatformException(code: 'camera_access_denied'),
    )));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('inbody-camera')));
    await _settle(tester);

    // Not an English platform exception in red: a sentence he can act on, and
    // the door to the permission.
    expect(find.byKey(const Key('inbody-capture-error')), findsOneWidget);
    expect(find.byKey(const Key('inbody-open-settings')), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
  });
}

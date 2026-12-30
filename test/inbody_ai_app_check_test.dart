// App Check is a doorbell, not a key.
//
// The token is fetched before the request, and a phone that cannot get one must
// still ask the model: a console registration is not something a member can fix
// from his phone. This file proves the request goes out without the token, and
// that the two empty answers — the server saying no, and the phone never
// reaching it — are told apart in the sentence the member reads.

import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/inbody_reader.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/inbody/read_strategy.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_capture_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The phone's reader, answering with whatever the test hands it.
class _Reader implements InBodyReader {
  _Reader(this.result, {this.error});

  final InBodyRead result;

  /// When set, the reader does not run at all: this is the phone's own reader
  /// failing, which is the case where the model's story explains the form.
  final Object? error;
  int calls = 0;

  @override
  Future<InBodyRead> read(String imagePath,
      {void Function(ReadPass pass)? onPass}) async {
    calls++;
    onPass?.call(ReadPass.raw);
    if (error != null) {
      throw error!;
    }
    return result;
  }

  @override
  Future<List<TextRow>> rowsOf(Uint8List bytes) async => const <TextRow>[];

  @override
  Future<void> close() async {}
}

/// A model that never answers: it throws what the real one throws.
class _ThrowingModel implements InBodyAiReader {
  _ThrowingModel(this.error);

  final Object error;
  int calls = 0;

  @override
  Future<InBodyRead> read(Uint8List image) async {
    calls++;
    throw error;
  }

  @override
  Future<void> close() async {}
}

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

/// Runs the capture screen against a model that throws [error] and a phone
/// reader that comes up empty, and leaves the screen on the empty form.
Future<({_Reader reader, _ThrowingModel model})> _readWithFailingModel(
  WidgetTester tester,
  Object error, {
  bool deviceReaderRuns = true,
}) async {
  final MemoryInBodyStore store = MemoryInBodyStore();
  final MockApiClient api =
      MockApiClient(latency: Duration.zero, inBodyStore: store);
  final _Reader reader = _Reader(
    const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      failure: InBodyFailure.noTextSeen,
    ),
    error: deviceReaderRuns ? null : Exception('the phone reader did not run'),
  );
  final _ThrowingModel model = _ThrowingModel(error);
  final Directory dir = Directory.systemTemp.createTempSync('appcheck');
  final File photo = File('${dir.path}/sheet.png')
    ..writeAsBytesSync(<int>[137, 80, 78, 71]);

  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(_app(InBodyCaptureScreen(
    api: api,
    memberId: 'm1',
    reader: reader,
    aiReader: model,
    initialPhotoPath: photo.path,
    pictureForAi: (String path) async => Uint8List.fromList(<int>[1, 2, 3]),
  )));
  await _settle(tester);
  tester.widget<AppButton>(find.byKey(const Key('inbody-read'))).onPressed!();
  await _settle(tester);
  await tester.tap(find.byKey(const Key('ai-consent-accept')));
  await _settle(tester);
  return (reader: reader, model: model);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('the token is a doorbell', () {
    test('a token that cannot be had still sends the request', () async {
      bool? sentWithAppCheck;
      int sends = 0;
      final GeminiInBodyReader reader = GeminiInBodyReader(
        appCheckToken: () async => throw Exception('App Check not registered'),
        send: ({required bool appCheck, required Uint8List image}) async {
          sends++;
          sentWithAppCheck = appCheck;
          return '{"weight": 82.4}';
        },
      );

      final InBodyRead read =
          await reader.read(Uint8List.fromList(<int>[1, 2, 3]));

      expect(sends, 1, reason: 'the request must still be made');
      expect(sentWithAppCheck, isFalse);
      expect(read.values[InBodyField.weight]?.value, 82.4);
    });

    test('a token that comes back rides along', () async {
      bool? sentWithAppCheck;
      final GeminiInBodyReader reader = GeminiInBodyReader(
        appCheckToken: () async => 'token',
        send: ({required bool appCheck, required Uint8List image}) async {
          sentWithAppCheck = appCheck;
          return '{"weight": 82.4}';
        },
      );

      await reader.read(Uint8List.fromList(<int>[1, 2, 3]));

      expect(sentWithAppCheck, isTrue);
    });

    test('a token that comes back empty is no token', () async {
      bool? sentWithAppCheck;
      final GeminiInBodyReader reader = GeminiInBodyReader(
        appCheckToken: () async => null,
        send: ({required bool appCheck, required Uint8List image}) async {
          sentWithAppCheck = appCheck;
          return '{"weight": 82.4}';
        },
      );

      await reader.read(Uint8List.fromList(<int>[1, 2, 3]));

      expect(sentWithAppCheck, isFalse);
    });
  });

  group('two empty answers, two sentences', () {
    test('the server saying no is aiRefused, not a network story', () async {
      final GeminiInBodyReader reader = GeminiInBodyReader(
        appCheckToken: () async => null,
        send: ({required bool appCheck, required Uint8List image}) async {
          throw FirebaseAIException('PERMISSION_DENIED');
        },
      );

      final InBodyRead read =
          await reader.read(Uint8List.fromList(<int>[1, 2, 3]));

      expect(read.values, isEmpty);
      expect(read.failure, InBodyFailure.aiRefused);
    });

    test('no route to the model is aiUnreachable', () async {
      final GeminiInBodyReader reader = GeminiInBodyReader(
        appCheckToken: () async => null,
        send: ({required bool appCheck, required Uint8List image}) async {
          throw const SocketException('no network');
        },
      );

      final InBodyRead read =
          await reader.read(Uint8List.fromList(<int>[1, 2, 3]));

      expect(read.values, isEmpty);
      expect(read.failure, InBodyFailure.aiUnreachable);
    });

    test('the refusal is the sentence even when the phone found nothing', () {
      expect(
        reasonForEmptyRead(InBodyFailure.noTextSeen, InBodyFailure.aiRefused),
        InBodyFailure.aiRefused,
      );
      // The phone's own reader ran and found nothing: that sentence is better
      // than a network story about a model that was never the problem.
      expect(
        reasonForEmptyRead(
            InBodyFailure.noTextSeen, InBodyFailure.aiUnreachable),
        InBodyFailure.noTextSeen,
      );
      // The phone's reader did not run either: the model's story explains it.
      expect(
        reasonForEmptyRead(
            InBodyFailure.recognizerFailed, InBodyFailure.aiUnreachable),
        InBodyFailure.aiUnreachable,
      );
      expect(
        reasonForEmptyRead(InBodyFailure.recognizerFailed, null),
        InBodyFailure.recognizerFailed,
      );
    });
  });

  group('on the screen', () {
    testWidgets('a refused request falls back to the phone, and says so',
        (WidgetTester tester) async {
      final ({_Reader reader, _ThrowingModel model}) run =
          await _readWithFailingModel(
        tester,
        FirebaseAIException('PERMISSION_DENIED'),
      );

      expect(run.model.calls, 1);
      expect(run.reader.calls, 1, reason: 'the phone still reads the sheet');
      expect(find.textContaining('اترفضت من السيرفر'), findsOneWidget);
      expect(find.textContaining('اتأكد من الشبكة'), findsNothing);
    });

    testWidgets('no network says network, and not that the server refused',
        (WidgetTester tester) async {
      final ({_Reader reader, _ThrowingModel model}) run =
          await _readWithFailingModel(
        tester,
        const SocketException('offline'),
        deviceReaderRuns: false,
      );

      expect(run.reader.calls, 1);
      expect(find.textContaining('اتأكد من الشبكة'), findsOneWidget);
      expect(find.textContaining('اترفضت من السيرفر'), findsNothing);
    });
  });
}

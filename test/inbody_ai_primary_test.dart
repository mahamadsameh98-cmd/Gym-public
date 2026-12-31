// The model reads first, the phone's own reader is the fallback, and every
// failure has a sentence the member can act on.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/inbody_reader.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/inbody/read_strategy.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_capture_screen.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OnDevice implements InBodyReader {
  _OnDevice(this.result);

  final InBodyRead result;
  int calls = 0;

  @override
  Future<InBodyRead> read(String imagePath,
      {void Function(ReadPass pass)? onPass}) async {
    calls++;
    return result;
  }

  @override
  Future<List<TextRow>> rowsOf(Uint8List bytes) async => const <TextRow>[];

  @override
  Future<void> close() async {}
}

class _Model implements InBodyAiReader {
  _Model(this.result, {this.throws = false});

  final InBodyRead result;
  final bool throws;
  int calls = 0;

  @override
  Future<InBodyRead> read(Uint8List image) async {
    calls++;
    if (throws) {
      throw StateError('no network');
    }
    return result;
  }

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
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

InBodyRead _read(Map<InBodyField, double> values, {InBodyFailure failure = InBodyFailure.none}) =>
    InBodyRead(
      values: <InBodyField, InBodyValue>{
        for (final MapEntry<InBodyField, double> e in values.entries)
          e.key: InBodyValue(value: e.value, raw: '${e.value}'),
      },
      failure: failure,
    );

File _photo() {
  final Directory dir = Directory.systemTemp.createTempSync('inbody-ai');
  return File('${dir.path}/report.png')
    ..writeAsBytesSync(<int>[137, 80, 78, 71]);
}

Future<void> _open(WidgetTester tester, {
  required InBodyReader onDevice,
  required InBodyAiReader model,
}) async {
  final MockApiClient api = MockApiClient(
    latency: Duration.zero,
    inBodyStore: MemoryInBodyStore(),
  );
  final File photo = _photo();
  tester.view.physicalSize = const Size(430, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_app(InBodyCaptureScreen(
    api: api,
    memberId: 'm1',
    reader: onDevice,
    aiReader: model,
    initialPhotoPath: photo.path,
    pictureForAi: (String path) async => Uint8List.fromList(<int>[1, 2, 3]),
  )));
  await _settle(tester);
  final AppButton read = tester.widget<AppButton>(
    find.byKey(const Key('inbody-read')),
  );
  read.onPressed!();
  await _settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a read missing any field counts as incomplete', () {
    expect(readIsIncomplete(_read(<InBodyField, double>{})), isTrue);
    expect(
      readIsIncomplete(_read(<InBodyField, double>{
        InBodyField.weight: 82.4,
        InBodyField.bodyFatPercent: 24,
        InBodyField.skeletalMuscle: 33,
        InBodyField.bmi: 27,
      })),
      isTrue,
    );
    expect(
      readIsIncomplete(_read(<InBodyField, double>{
        for (final InBodyField f in InBodyField.values) f: 1,
      })),
      isFalse,
    );
  });

  testWidgets('an incomplete on-device read offers the model',
      (WidgetTester tester) async {
    final _OnDevice onDevice = _OnDevice(_read(<InBodyField, double>{
      InBodyField.weight: 82.4,
    }));
    final _Model model = _Model(_read(<InBodyField, double>{
      InBodyField.weight: 82.4,
      InBodyField.bodyFatPercent: 24,
    }));
    await _open(tester, onDevice: onDevice, model: model);

    expect(find.text('نقرا التقرير بالذكاء الاصطناعي؟'), findsOneWidget);
    expect(model.calls, 0);
  });

  testWidgets('saying yes reads with the model and shows its numbers',
      (WidgetTester tester) async {
    final _OnDevice onDevice = _OnDevice(_read(<InBodyField, double>{
      InBodyField.weight: 82.4,
    }));
    final _Model model = _Model(_read(<InBodyField, double>{
      InBodyField.weight: 83.1,
      InBodyField.bodyFatPercent: 24.6,
    }));
    await _open(tester, onDevice: onDevice, model: model);

    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    expect(model.calls, 1);
    // The model's numbers, not the phone's: 83.1 is on the form.
    expect(find.text('83.1'), findsOneWidget);
    expect(find.text('82.4'), findsNothing);
    expect(onDevice.calls, 0);
  });

  testWidgets('saying no reads nothing and never calls the model',
      (WidgetTester tester) async {
    final _OnDevice onDevice = _OnDevice(_read(<InBodyField, double>{
      InBodyField.weight: 82.4,
    }));
    final _Model model = _Model(_read(<InBodyField, double>{
      InBodyField.weight: 83.1,
    }));
    await _open(tester, onDevice: onDevice, model: model);

    await tester.tap(find.byKey(const Key('ai-consent-decline')));
    await _settle(tester);

    expect(model.calls, 0);
    expect(onDevice.calls, 0, reason: 'the phone is not a second reader');
    expect(find.text('82.4'), findsNothing);
    expect(find.byKey(const Key('inbody-ai-note')), findsOneWidget);
  });

  testWidgets('a model that fails leaves the boxes empty and says why',
      (WidgetTester tester) async {
    final _OnDevice onDevice = _OnDevice(_read(<InBodyField, double>{
      InBodyField.weight: 82.4,
    }));
    final _Model model = _Model(_read(<InBodyField, double>{}), throws: true);
    await _open(tester, onDevice: onDevice, model: model);

    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    expect(model.calls, 1);
    expect(onDevice.calls, 0);
    expect(find.text('82.4'), findsNothing);
    expect(find.byKey(const Key('inbody-ai-note')), findsOneWidget);
    expect(find.byKey(const Key('inbody-retry')), findsOneWidget);
  });

  testWidgets('both readers empty says which one failed, not a blank stop',
      (WidgetTester tester) async {
    final _OnDevice onDevice = _OnDevice(_read(
      <InBodyField, double>{},
      failure: InBodyFailure.recognizerFailed,
    ));
    final _Model model = _Model(_read(<InBodyField, double>{}), throws: true);
    await _open(tester, onDevice: onDevice, model: model);

    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    // The phone's reader ran and found nothing to read: the sentence names
    // that, and the form is still his to fill.
    expect(find.textContaining('ما لقاش كلام في الصورة'), findsOneWidget);
    expect(find.byKey(const Key('inbody-save')), findsOneWidget);
  });

  testWidgets('a read that saw no words says so in its own words',
      (WidgetTester tester) async {
    final _OnDevice onDevice = _OnDevice(_read(
      <InBodyField, double>{},
      failure: InBodyFailure.noTextSeen,
    ));
    final _Model model = _Model(_read(<InBodyField, double>{}), throws: true);
    await _open(tester, onDevice: onDevice, model: model);
    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    expect(find.textContaining('ما لقاش كلام في الصورة'), findsOneWidget);
  });

  testWidgets('a read that found words but placed nothing says that instead',
      (WidgetTester tester) async {
    // Text in the picture, no number placed against a field.
    final _OnDevice onDevice = _OnDevice(const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      text: 'Body Weight 82.4 kg  Body Fat Mass 18.1 kg',
      failure: InBodyFailure.nothingPlaced,
    ));
    final _Model model = _Model(_read(<InBodyField, double>{}), throws: true);
    await _open(tester, onDevice: onDevice, model: model);
    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    expect(find.textContaining('أنهي رقم لأنهي قياس'), findsOneWidget);
  });
}

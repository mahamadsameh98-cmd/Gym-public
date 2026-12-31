// No network, and the phone's own reader has to carry the read.
//
// The model is asked first, so this is the path a member on a train takes: he
// photographs the sheet, agrees, the request fails, and the on-device reader
// answers. The numbers he sees here come from the same parser the real phone
// uses, run over the synthetic InBody270 sheet, not from a hand-written map.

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
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/synthetic_sheet.dart';

/// The phone's reader, with the real parser behind it.
class _OfflineReader implements InBodyReader {
  _OfflineReader(this.result);

  final InBodyRead result;
  int calls = 0;

  @override
  Future<InBodyRead> read(String imagePath,
      {void Function(ReadPass pass)? onPass}) async {
    calls++;
    onPass?.call(ReadPass.raw);
    return result;
  }

  @override
  Future<List<TextRow>> rowsOf(Uint8List bytes) async => const <TextRow>[];

  @override
  Future<void> close() async {}
}

/// The model with no network: the request throws, which is what the screen has
/// to survive.
class _OfflineModel implements InBodyAiReader {
  int calls = 0;

  @override
  Future<InBodyRead> read(Uint8List image) async {
    calls++;
    throw const SocketException('no network');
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('no network: the model fails, the screen says so, and nothing '
      'from the phone lands in a field', (WidgetTester tester) async {
    // What the phone's own recogniser gives the parser on the synthetic sheet.
    final InBodyRead onDevice = parseInBody(syntheticRows(loadSyntheticDump()));
    expect(onDevice.values[InBodyField.weight], isNotNull);

    final MemoryInBodyStore store = MemoryInBodyStore();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, inBodyStore: store);
    final _OfflineReader reader = _OfflineReader(onDevice);
    final _OfflineModel model = _OfflineModel();
    final Directory dir = Directory.systemTemp.createTempSync('offline');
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

    final AppButton read = tester.widget<AppButton>(
      find.byKey(const Key('inbody-read')),
    );
    read.onPressed!();
    await _settle(tester);

    // The model is asked first, and the member is told what leaves the phone.
    expect(find.text('نقرا التقرير بالذكاء الاصطناعي؟'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ai-consent-accept')));
    await _settle(tester);

    // The request failed and the phone's reader was not asked at all: a number
    // from a reader that guesses is worse than an empty box.
    expect(model.calls, 1);
    expect(reader.calls, 0);
    expect(find.text('68.5'), findsNothing);
    // The screen says what happened, and offers to ask again.
    expect(find.byKey(const Key('inbody-ai-note')), findsOneWidget);
    expect(find.byKey(const Key('inbody-retry')), findsOneWidget);
    // The fields are still his to fill, and saving still works with no network.
    await tester.enterText(
        find.byKey(const Key('inbody-field-weight')), '68.5');
    await _settle(tester);
    final AppButton save = tester.widget<AppButton>(
      find.byKey(const Key('inbody-save')),
    );
    expect(save.onPressed, isNotNull);
    save.onPressed!();
    await _settle(tester);
    expect((await store.read('m1')), hasLength(1));
    expect((await store.read('m1')).single.values[InBodyField.weight]?.value,
        68.5);
  });

  testWidgets('no network: a sentence, then typing',
      (WidgetTester tester) async {
    final MemoryInBodyStore store = MemoryInBodyStore();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, inBodyStore: store);
    final _OfflineReader reader = _OfflineReader(const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      failure: InBodyFailure.noTextSeen,
    ));
    final _OfflineModel model = _OfflineModel();
    final Directory dir = Directory.systemTemp.createTempSync('offline2');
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

    expect(find.byKey(const Key('inbody-ai-note')), findsOneWidget);
    expect(find.byKey(const Key('inbody-retry')), findsOneWidget);
    // Nothing is saved off a picture nobody could read.
    expect(await store.read('m1'), isEmpty);
  });
}

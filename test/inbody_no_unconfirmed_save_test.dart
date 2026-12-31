import 'package:flutter/material.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_reader.dart';
import 'package:gym_reach/data/inbody/read_strategy.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_capture_screen.dart';
import 'package:gym_reach/models/inbody.dart';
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

class _Reader implements InBodyReader {
  @override
  Future<InBodyRead> read(String path,
      {void Function(ReadPass pass)? onPass}) async {
    onPass?.call(ReadPass.raw);
    return const InBodyRead(
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: 82.4),
        InBodyField.bodyFatPercent: InBodyValue(value: 21.2),
      },
      text: 'synthetic',
    );
  }

  /// No words of its own: this fake has no recogniser, so the picture cannot
  /// be checked and is never sent.
  @override
  Future<List<TextRow>> rowsOf(Uint8List bytes) async => const <TextRow>[];

  @override
  Future<void> close() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('reading a sheet writes nothing until the member confirms it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String me = (await api.currentMember()).id;

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: InBodyCaptureScreen(
          api: api,
          memberId: me,
          reader: _Reader(),
          aiReader: _AiReader(
            const InBodyRead(values: <InBodyField, InBodyValue>{}),
          ),
          initialPhotoPath: '/tmp/synthetic-sheet.png',
        ),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // The read has run and the confirmation screen is on top of it.
    expect(find.byType(InBodyCaptureScreen), findsOneWidget);
    final List<InBodyReading> saved = await api.inBodyReadings(me);
    expect(saved, isEmpty,
        reason: 'a read is not a reading until the member confirms it');
  });
}

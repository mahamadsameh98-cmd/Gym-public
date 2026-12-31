// A blank form owes the member the whole reason.
//
// On a real phone the AI reader was asked, the server never answered, and the
// phone's own reader came back with damaged lines: the screen showed a blank
// form and one sentence about the phone's reader. That sentence was true and
// incomplete — the member could not tell whether this was the best the app can
// do. It is not: the second reader was simply not available, and the line says
// so beside the reason.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, AppTokens t) => TokensScope(
      tokens: t,
      child: MaterialApp(theme: buildAppTheme(t), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('an empty read says the model was not available too',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(
      InBodyConfirmScreen(
        api: api,
        memberId: 'GR-1',
        read: const InBodyRead(values: <InBodyField, InBodyValue>{}),
        emptyReason: InBodyFailure.nothingPlaced,
        aiUnavailable: true,
      ),
      const NavyTokens(),
    ));
    await _settle(tester);

    final String line = tester
        .widget<Text>(find.byKey(const Key('inbody-read-count')))
        .data!;
    expect(line, contains('الذكاء الاصطناعي مش متاح دلوقتي'));
    // The phone's own reason is still there: the member is told both things.
    expect(line, contains('اكتب الأرقام بإيدك'));
  });

  testWidgets('when the model answered, the line does not blame it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(
      InBodyConfirmScreen(
        api: api,
        memberId: 'GR-1',
        read: const InBodyRead(values: <InBodyField, InBodyValue>{}),
        emptyReason: InBodyFailure.noTextSeen,
        aiUnavailable: false,
      ),
      const NavyTokens(),
    ));
    await _settle(tester);

    final String line = tester
        .widget<Text>(find.byKey(const Key('inbody-read-count')))
        .data!;
    expect(line, isNot(contains('الذكاء الاصطناعي')));
    expect(line, contains('ما لقاش كلام في الصورة'));
  });

  testWidgets('a half-filled form still says the model did not answer',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(
      InBodyConfirmScreen(
        api: api,
        memberId: 'GR-1',
        read: const InBodyRead(values: <InBodyField, InBodyValue>{
          InBodyField.weight: InBodyValue(value: 60.6, confidence: 1, raw: 'AI'),
        }),
        aiNote: 'الذكاء الاصطناعي اترفض من السيرفر (مش مشكلة نت عندك).',
      ),
      const NavyTokens(),
    ));
    await _settle(tester);

    // The count line says what came off the sheet, and the note says why it was
    // not more: three boxes filled with no reason is the screen that made a
    // member ask what went wrong.
    expect(find.byKey(const Key('inbody-read-count')), findsOneWidget);
    expect(find.byKey(const Key('inbody-ai-note')), findsOneWidget);
    expect(find.textContaining('الذكاء الاصطناعي اترفض'), findsOneWidget);
  });
}

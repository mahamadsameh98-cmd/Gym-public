// Only a clean anchor fills a box.
//
// The bug this guards: a wrong number was pre-filled with a small «راجع الرقم»
// under it, and a member who does not read every line presses save. An empty
// box he has to fill is the safer failure, and the line the camera saw is
// shown underneath so he reads his own sheet.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a sure number is filled in, an unsure one is left to him',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const InBodyRead read = InBodyRead(
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: 73.4, raw: 'Weight 73.4 kg'),
      },
      suspects: <InBodyField, String>{
        InBodyField.bodyFatPercent: 'Body Fat 26.4 10.0 ~ 20.0',
      },
      text: 'Weight 73.4 kg\nBody Fat 26.4 10.0 ~ 20.0',
    );

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: InBodyConfirmScreen(
          api: MockApiClient(latency: Duration.zero),
          memberId: 'm1',
          read: read,
        ),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    final TextField weight = tester.widget<TextField>(
        find.byKey(const Key('inbody-field-weight')));
    expect(weight.controller!.text, '73.4');

    final TextField fat = tester.widget<TextField>(
        find.byKey(const Key('inbody-field-bodyFatPercent')));
    expect(fat.controller!.text, isEmpty);

    // And the line it saw is shown, so he can read the sheet and type it.
    expect(find.byKey(const Key('inbody-seen-bodyFatPercent')), findsOneWidget);
    expect(find.textContaining('10.0 ~ 20.0'), findsOneWidget);
  });
}

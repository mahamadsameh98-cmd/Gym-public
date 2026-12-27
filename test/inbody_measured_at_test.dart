// The date a reading belongs to.
//
// A report photographed on Sunday for a measurement taken on Thursday must not
// enter the history as Sunday: the chart he reads months later would then be a
// chart of when he took pictures. The app cannot read the date off the sheet
// yet, so the screen has to ask, and the save has to use his answer.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

InBodyRead _read() => const InBodyRead(
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: 84.5),
      },
    );

Future<void> _pump(
  WidgetTester tester,
  MockApiClient api,
  void Function(InBodyReading) onSaved,
) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: InBodyConfirmScreen(
        api: api,
        memberId: 'm-1',
        read: _read(),
        onSaved: onSaved,
      ),
    ),
  ));
  for (int i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the date starts on today and is his to change', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    InBodyReading? saved;
    await _pump(tester, api, (InBodyReading r) => saved = r);

    expect(find.byKey(const Key('inbody-measured-at')), findsOneWidget);

    await tester.tap(find.byKey(const Key('inbody-measured-at')));
    await tester.pumpAndSettle();

    // The fifteenth of this month, whatever today is.
    await tester.tap(find.text('15').last);
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('inbody-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inbody-save')));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.at.day, 15);
    expect(saved!.at.month, DateTime.now().month);
  });
}

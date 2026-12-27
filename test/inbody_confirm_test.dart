// The confirmation screen is the one gate between a camera read and the
// member's history: nothing is saved until he taps save, and what is saved is
// what he left in the fields.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _report = '''
Body Weight            82.4 kg
Skeletal Muscle Mass   35.1 kg
Body Fat Mass          18.6 kg
Body Fat               22.6 %
''';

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

  for (final AppTokens t in <AppTokens>[const NavyTokens(), const IvoryTokens()]) {
    testWidgets('a read is not saved until the member saves it (${t.runtimeType})',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final MemoryInBodyStore store = MemoryInBodyStore();
      final MockApiClient api =
          MockApiClient(latency: Duration.zero, inBodyStore: store);
      final InBodyRead read = parseInBodyText(_report);

      await tester.pumpWidget(_app(
        InBodyConfirmScreen(api: api, memberId: 'GR-1', read: read),
        t,
      ));
      await _settle(tester);

      // The read is on screen, and nothing has been written yet.
      expect(find.text('82.4'), findsOneWidget);
      expect(await store.read('GR-1'), isEmpty);

      // A field the report did not print is empty and can be typed. It carries
      // no caption of its own: the count line at the top of the block says how
      // many came off the sheet, and eleven repeats of the same sentence turn a
      // helpful screen into a complaint.
      expect(find.byKey(const Key('inbody-field-bmi')), findsOneWidget);
      expect(find.byKey(const Key('inbody-read-bmi')), findsNothing);
      await tester.enterText(
          find.byKey(const Key('inbody-field-bmi')), '26');
      await _settle(tester);

      // The member corrects a number the camera read.
      await tester.enterText(
          find.byKey(const Key('inbody-field-weight')), '82.9');
      await _settle(tester);

      await tester.ensureVisible(find.byKey(const Key('inbody-save')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('inbody-save')));
      await _settle(tester);

      final List<InBodyReading> saved = await store.read('GR-1');
      expect(saved, hasLength(1));
      expect(saved.single.of(InBodyField.weight), 82.9);
      expect(saved.single.of(InBodyField.bmi), 26);
      expect(find.byKey(const Key('inbody-saved')), findsOneWidget);
    });
  }

  testWidgets('a read with no weight cannot be saved', (WidgetTester tester) async {
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, inBodyStore: MemoryInBodyStore());
    await tester.pumpWidget(_app(
      InBodyConfirmScreen(
        api: api,
        memberId: 'GR-1',
        read: parseInBodyText('Body Fat 22.6 %'),
      ),
      const NavyTokens(),
    ));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('inbody-save')));
    await _settle(tester);
    final AppButton button = tester.widget<AppButton>(
      find.byKey(const Key('inbody-save')),
    );
    expect(button.onPressed, isNull);
  });
}

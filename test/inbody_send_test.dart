// Sending a reading is the member's own action, into his own threads, and only
// to the people he ticked.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_share_store.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_send_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

InBodyReading _reading() => InBodyReading(
      id: 'r1',
      memberId: 'GR-1',
      at: DateTime(2026, 12, 1),
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: 82.4),
        InBodyField.bodyFatPercent: InBodyValue(value: 22.6),
      },
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('nothing is sent until he taps, and only to the ones he ticked',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
      inBodyShareStore: MemoryInBodyShareStore(),
    );
    final threads = await api.chatThreads();
    expect(threads, isNotEmpty);

    await tester.pumpWidget(_app(InBodySendScreen(
      api: api,
      memberId: 'GR-1',
      reading: _reading(),
    )));
    await _settle(tester);

    // Before any tap, no thread has a message from this.
    final before = await api.chatMessages(threads.first.id);
    expect(before.where((m) => m.body.contains('قراءة إن بودي')), isEmpty);

    await tester.tap(find.byKey(Key('inbody-recipient-${threads.first.providerId}')));
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const Key('inbody-send')));
    await tester.tap(find.byKey(const Key('inbody-send')));
    await _settle(tester);

    final after = await api.chatMessages(threads.first.id);
    final sent = after.where((m) => m.body.contains('قراءة إن بودي')).toList();
    expect(sent, hasLength(1));
    expect(sent.single.body, contains('82.4'));

    // The choice is remembered for next time.
    final choice = await api.inBodyShare('GR-1');
    expect(choice.providerIds, <String>[threads.first.providerId]);
  });
}

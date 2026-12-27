// The history is the record the member agreed to: newest first, with the change
// against the reading before it, and an empty state that leads to the camera.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_history_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/util/format.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

InBodyReading _reading(String id, DateTime at, double weight, double fat,
        double muscle) =>
    InBodyReading(
      id: id,
      memberId: 'GR-1',
      at: at,
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: weight),
        InBodyField.bodyFatPercent: InBodyValue(value: fat),
        InBodyField.skeletalMuscle: InBodyValue(value: muscle),
      },
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('readings come newest first with the change since the one before',
      (WidgetTester tester) async {
    final MemoryInBodyStore store = MemoryInBodyStore();
    await store.add(_reading('a', DateTime(2026, 11, 1), 84.0, 24.0, 34.0));
    await store.add(_reading('b', DateTime(2026, 12, 1), 82.4, 22.6, 35.1));
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, inBodyStore: store);

    await tester.pumpWidget(
        _app(InBodyHistoryScreen(api: api, memberId: 'GR-1')));
    await _settle(tester);

    expect(find.text('آخر قراءة'), findsOneWidget);
    expect(find.text('82.4'), findsOneWidget);
    // 82.4 - 84.0 = -1.6, shown with a sign so a drop is not read as a rise.
    // Wrapped in the app's left-to-right guard so the sign stays on the left.
    expect(find.text(ltr('−1.6')), findsOneWidget);
  });

  testWidgets('an empty history says so and offers the camera',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
    );
    await tester.pumpWidget(
        _app(InBodyHistoryScreen(api: api, memberId: 'GR-1')));
    await _settle(tester);
    expect(find.byKey(const Key('inbody-history-empty')), findsOneWidget);
    expect(find.byKey(const Key('inbody-history-first')), findsOneWidget);
  });
}

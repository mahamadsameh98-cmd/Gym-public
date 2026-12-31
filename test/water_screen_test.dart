// Water is a door on «تقدّمي», and the screen behind it is the tracker.
//
// It used to be a card sitting open on the tab: a label, two buttons, a
// settings toggle and five fields. He asked for one row that opens the tracker,
// the same shape as the rest timer, so this proves the row is the only thing on
// the tab, that tapping it opens the screen, and that the screen keeps counting
// past the three-litre target.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/rest_timer.dart' show NoopRestAlarm;
import 'package:gym_reach/data/training/water_tracker.dart';
import 'package:gym_reach/features/progress/water_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Clock {
  DateTime at = DateTime(2026, 12, 31, 12);
  DateTime call() => at;
}

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the tab carries one row, not the tracker',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      Scaffold(body: WaterButton(memberId: 'm1')),
    ));
    await _settle(tester);

    expect(find.byKey(const Key('water-button')), findsOneWidget);
    // None of the tracker's detail is on this screen.
    expect(find.byKey(const Key('water-card')), findsNothing);
    expect(find.byKey(const Key('water-add')), findsNothing);
    expect(find.byKey(const Key('water-label')), findsNothing);
  });

  testWidgets('the row opens the water screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      Scaffold(body: WaterButton(memberId: 'm1')),
    ));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('water-button')));
    await _settle(tester);

    expect(find.byType(WaterScreen), findsOneWidget);
    expect(find.byKey(const Key('water-card')), findsOneWidget);
    expect(find.byKey(const Key('water-add')), findsOneWidget);
  });

  testWidgets('the screen keeps counting past three litres',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _Clock clock = _Clock();
    final WaterTracker water =
        WaterTracker(memberId: 'm1', store: WaterStore(), now: clock.call);
    addTearDown(water.dispose);

    await tester.pumpWidget(_app(
      WaterScreen(memberId: 'm1', tracker: water, alarm: const NoopRestAlarm()),
    ));
    await _settle(tester);

    for (int i = 0; i < 13; i++) {
      await tester.tap(find.byKey(const Key('water-add')));
      await _settle(tester);
    }

    expect(water.totalMl, 3250);
    expect(water.reachedTarget, isTrue);
    expect(find.text('3.25 من 3 لتر'), findsOneWidget);
  });

  testWidgets('he sets his own reminder times in the screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _Clock clock = _Clock();
    final WaterTracker water =
        WaterTracker(memberId: 'm1', store: WaterStore(), now: clock.call);
    addTearDown(water.dispose);

    await tester.pumpWidget(_app(
      WaterScreen(memberId: 'm1', tracker: water, alarm: const NoopRestAlarm()),
    ));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('water-settings-toggle')));
    await _settle(tester);

    // The times editor is there, and it says what happens with none set.
    expect(find.byKey(const Key('water-time-add')), findsOneWidget);
    expect(find.byKey(const Key('water-times-computed')), findsOneWidget);
  });
}

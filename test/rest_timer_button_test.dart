// The timer is a door on «تقدّمي», and the screen behind it is the timer.
//
// It used to be a card: a clock, six quick buttons, two fields and three more
// buttons sitting open on the tab a member uses between exercises. He asked for
// one row that opens the timer instead, so this proves the row is the only
// thing on the tab and that tapping it opens the screen with the clock on it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/rest_timer.dart';
import 'package:gym_reach/features/progress/rest_timer_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A controller that neither rings nor reads a real clock.
RestTimerController _quiet(String memberId) => RestTimerController(
      memberId: memberId,
      store: RestTimerStore(),
      alarm: const NoopRestAlarm(),
      now: () => DateTime(2026, 12, 31, 18),
    );

Widget _app(Widget home, AppTokens t) => TokensScope(
      tokens: t,
      child: MaterialApp(theme: buildAppTheme(t), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the tab carries one row, not a clock', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      Scaffold(body: RestTimerButton(memberId: 'm1')),
      const NavyTokens(),
    ));
    await _settle(tester);

    expect(find.byKey(const Key('rest-timer-button')), findsOneWidget);
    // None of the timer's detail is on this screen.
    expect(find.byKey(const Key('rest-timer-clock')), findsNothing);
    expect(find.byKey(const Key('rest-quick-30')), findsNothing);
  });

  testWidgets('the row opens the timer screen', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(
      Scaffold(body: RestTimerButton(memberId: 'm1')),
      const NavyTokens(),
    ));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('rest-timer-button')));
    await _settle(tester);

    expect(find.byType(RestTimerScreen), findsOneWidget);
    expect(find.byKey(const Key('rest-timer-clock')), findsOneWidget);
  });

  testWidgets('the screen runs the timer it was handed',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final RestTimerController controller = _quiet('m1');
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(
      RestTimerScreen(memberId: 'm1', controller: controller),
      const NavyTokens(),
    ));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('rest-quick-60')));
    await _settle(tester);
    expect(controller.isRunning, isTrue);
    expect(controller.remaining.inSeconds, greaterThan(0));
  });
}

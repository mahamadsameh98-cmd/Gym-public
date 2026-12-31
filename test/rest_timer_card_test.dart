import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/rest_timer.dart';
import 'package:gym_reach/features/progress/rest_timer_card.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The card the member actually touches: the quick buttons, the clock, and the
/// two ways to stop it.

class _Clock {
  DateTime at = DateTime(2026, 12, 31, 18);

  DateTime call() => at;
}

Widget _screen(RestTimerController timer) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: SingleChildScrollView(
            child: RestTimerCard(memberId: 'm-1', controller: timer),
          ),
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a quick button starts a rest and the clock shows it',
      (WidgetTester tester) async {
    final _Clock clock = _Clock();
    final RestTimerController timer = RestTimerController(
      memberId: 'm-1',
      store: RestTimerStore(),
      alarm: const NoopRestAlarm(),
      now: clock.call,
    );
    addTearDown(timer.dispose);

    await tester.pumpWidget(_screen(timer));
    await tester.pump();

    expect(find.byKey(const Key('rest-timer-clock')), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rest-quick-120')));
    await tester.pump();

    expect(timer.isRunning, isTrue);
    expect(find.text('02:00'), findsOneWidget);

    // A minute later, the screen shows a minute less: the number comes from the
    // clock, not from how many times a timer fired.
    clock.at = clock.at.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('01:00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rest-stop')));
    await tester.pump();
    expect(timer.isRunning, isFalse);
  });

  testWidgets('a duration outside the limits is refused out loud',
      (WidgetTester tester) async {
    final _Clock clock = _Clock();
    final RestTimerController timer = RestTimerController(
      memberId: 'm-1',
      store: RestTimerStore(),
      alarm: const NoopRestAlarm(),
      now: clock.call,
    );
    addTearDown(timer.dispose);

    await tester.pumpWidget(_screen(timer));
    await tester.pump();

    await tester.enterText(find.byKey(const Key('rest-minutes')), '61');
    await tester.tap(find.byKey(const Key('rest-start-typed')));
    await tester.pump();

    expect(timer.isRunning, isFalse);
    expect(find.textContaining('60 دقيقة'), findsOneWidget);
  });

  testWidgets('a typed duration inside the limits runs', (WidgetTester tester) async {
    final _Clock clock = _Clock();
    final RestTimerController timer = RestTimerController(
      memberId: 'm-1',
      store: RestTimerStore(),
      alarm: const NoopRestAlarm(),
      now: clock.call,
    );
    addTearDown(timer.dispose);

    await tester.pumpWidget(_screen(timer));
    await tester.pump();

    await tester.enterText(find.byKey(const Key('rest-minutes')), '1');
    await tester.enterText(find.byKey(const Key('rest-seconds')), '30');
    await tester.tap(find.byKey(const Key('rest-start-typed')));
    await tester.pump();

    expect(timer.isRunning, isTrue);
    expect(timer.remaining, const Duration(minutes: 1, seconds: 30));
    expect(find.text('01:30'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/rest_timer.dart' show NoopRestAlarm;
import 'package:gym_reach/data/training/water_tracker.dart';
import 'package:gym_reach/features/progress/water_card.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The card the member touches: one button, the line under it, and the
/// settings behind a toggle.

class _Clock {
  DateTime at = DateTime(2026, 12, 31, 12);
  DateTime call() => at;
}

Widget _screen(WaterTracker tracker) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Scaffold(
          body: SingleChildScrollView(
            child: WaterCard(
              memberId: 'm-1',
              tracker: tracker,
              alarm: const NoopRestAlarm(),
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the button adds a serving and the line says where he is',
      (WidgetTester tester) async {
    final _Clock clock = _Clock();
    final WaterTracker water = WaterTracker(
      memberId: 'm-1',
      store: WaterStore(),
      now: clock.call,
    );
    addTearDown(water.dispose);

    await tester.pumpWidget(_screen(water));
    await tester.pumpAndSettle();

    expect(find.text('0 من 2 لتر'), findsOneWidget);

    await tester.tap(find.byKey(const Key('water-add')));
    await tester.pumpAndSettle();
    expect(find.text('0.25 من 2 لتر'), findsOneWidget);

    await tester.tap(find.byKey(const Key('water-undo')));
    await tester.pumpAndSettle();
    expect(find.text('0 من 2 لتر'), findsOneWidget);
  });

  testWidgets('a target he types is saved and the line follows it',
      (WidgetTester tester) async {
    final _Clock clock = _Clock();
    final WaterTracker water = WaterTracker(
      memberId: 'm-1',
      store: WaterStore(),
      now: clock.call,
    );
    addTearDown(water.dispose);

    await tester.pumpWidget(_screen(water));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('water-settings-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('water-target')), '3');
    await tester.tap(find.byKey(const Key('water-save')));
    await tester.pumpAndSettle();

    expect(water.settings.targetMl, 3000);
    expect(find.text('0 من 3 لتر'), findsOneWidget);
  });

  testWidgets('a setting outside the limits is refused out loud',
      (WidgetTester tester) async {
    final _Clock clock = _Clock();
    final WaterTracker water = WaterTracker(
      memberId: 'm-1',
      store: WaterStore(),
      now: clock.call,
    );
    addTearDown(water.dispose);

    await tester.pumpWidget(_screen(water));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('water-settings-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('water-target')), '9');
    await tester.tap(find.byKey(const Key('water-save')));
    await tester.pumpAndSettle();

    expect(water.settings.targetMl, 2000);
    expect(find.textContaining('من 0.5 لـ6 لتر'), findsOneWidget);
  });
}

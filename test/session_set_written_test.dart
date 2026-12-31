import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/features/training/exercise_tracking_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/models/lift_log.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A set logged in the session is a row on the device, not a number on a
/// screen.
///
/// The session used to keep a counter and write one record at the end, so a
/// member who logged two sets and lost the app kept neither. The row is now
/// written the moment the set is logged, with the movement's own load
/// convention on it, and it survives the app being closed.

void main() {
  testWidgets('a logged set is on the device, with its weight and convention',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    final Workout workout = await api.workout('full-body');
    final Member member = await api.currentMember();
    final PrefsLiftLogStore store = PrefsLiftLogStore();

    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: ExerciseTrackingScreen(
          api: api,
          workout: workout,
          store: store,
        ),
      ),
    ));
    // The library loads from the bundle, and the movement's picture with it.
    for (int i = 0; i < 12; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pump(const Duration(milliseconds: 80));
    }

    expect(find.byKey(const Key('session-weight')), findsOneWidget);
    // Nothing logged yet, so there is no row to put a picture on.
    expect(find.byKey(const Key('session-photo')), findsNothing);
    await tester.enterText(find.byKey(const Key('session-weight')), '40');
    await tester.enterText(find.byKey(const Key('session-reps')), '12');
    await tester.pump();

    await tester.tap(find.text('خلصت المجموعة'));
    for (int i = 0; i < 10; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(find.byKey(const Key('session-photo')), findsOneWidget,
        reason: 'a logged set can carry the picture of its machine');

    final List<LiftEntry> rows = await store.entries(member.id);
    expect(rows, hasLength(1),
        reason: 'one logged set is one row, written at once');
    expect(rows.single.weightKg, 40);
    expect(rows.single.reps, 12);
    expect(rows.single.sets, 1);
    expect(rows.single.state, LiftEntryState.local);
    // The convention travels with the number: a push-up's added weight is not
    // a bar's plates.
    expect(rows.single.load, LiftLoad.bodyweight);

    // A new store, the way the next launch reads it.
    final List<LiftEntry> afterRestart =
        await PrefsLiftLogStore().entries(member.id);
    expect(afterRestart, hasLength(1));
    expect(afterRestart.single.weightKg, 40);
    expect(afterRestart.single.reps, 12);
  });
}

@Tags(<String>['shots'])
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/lift_log_store.dart';
import 'package:gym_reach/features/progress/my_exercises_screen.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('probe', (WidgetTester tester) async {
    print('start');
    final List<CatalogExercise> lib =
        (await tester.runAsync(CatalogExercise.loadAll))!;
    print('loaded ${lib.length}');
    final CatalogExercise bench = lib.firstWhere((CatalogExercise e) => e.id == 73);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PrefsLiftLogStore store = PrefsLiftLogStore();
    print('store made');
    await store.select('m1', 73);
    print('selected');
    const AppTokens t = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: t,
      child: MaterialApp(
        theme: buildAppTheme(t),
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w ?? const SizedBox()),
        home: MyExercisesScreen(
          memberId: 'm1',
          store: store,
          catalog: Future<List<CatalogExercise>>.value(<CatalogExercise>[bench]),
        ),
      ),
    ));
    print('pumped widget');
    for (int i = 0; i < 3; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 120));
      print('frame $i');
    }
    print('done');
  });
}

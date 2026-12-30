// The day's log: pick a food, an optional weight, and the screen adds it up.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/food/food_catalog.dart';
import 'package:gym_reach/features/food/food_exclusions.dart';
import 'package:gym_reach/features/food/meal_log.dart';
import 'package:gym_reach/features/food/meal_log_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _fixture = '''
{"version":1,"builtFrom":"test","license":"test","items":[
{"id":"eg-001","name":"فول مدمس","nameEn":"Fava beans","synonyms":["فول"],
 "category":"legume","categoryName":"بقوليات",
 "per100":{"kcal":110,"protein":7.6,"fat":0.4,"carb":19.6,"fiber":5.4},
 "measures":[{"label":"طبق صغير","grams":170}],
 "source":{"kind":"usda_sr_legacy","id":"173757","credit":"USDA"}},
{"id":"eg-002","name":"كشري","nameEn":"Koshary","synonyms":["كشري مصري"],
 "category":"dish","categoryName":"أطباق مصرية",
 "per100":{"kcal":133.6,"protein":4.2,"fat":3.2,"carb":22.3,"fiber":1.9},
 "measures":[{"label":"طبق وسط","grams":350}],
 "source":{"kind":"computed","id":"recipe-1","credit":"محسوب","recipe":[]}}
]}
''';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a logged row keeps ids and grams, and the day adds them up', () {
    final FoodCatalog catalog = FoodCatalog.parse(_fixture);
    final MealLogDay day = todayFrom(
      entries: <MealLogEntry>[
        MealLogEntry(
          id: 'a',
          foodId: 'eg-001',
          grams: 200,
          at: DateTime(2026, 12, 30, 9),
        ),
        MealLogEntry(
          id: 'b',
          foodId: 'eg-002',
          grams: 350,
          at: DateTime(2026, 12, 30, 14),
        ),
        // Yesterday: not part of today's total.
        MealLogEntry(
          id: 'c',
          foodId: 'eg-001',
          grams: 100,
          at: DateTime(2026, 12, 29, 20),
        ),
      ],
      table: catalog.table,
      now: DateTime(2026, 12, 30, 22),
    );
    expect(day.rows, hasLength(2));
    // 110 * 2 + 133.6 * 3.5 = 220 + 467.6
    expect(day.kcal, closeTo(687.6, 0.01));
    expect(day.macros.protein, closeTo(7.6 * 2 + 4.2 * 3.5, 0.01));
  });

  test('a row whose food left the table is skipped, not shown blank', () {
    final FoodCatalog catalog = FoodCatalog.parse(_fixture);
    final MealLogDay day = todayFrom(
      entries: <MealLogEntry>[
        MealLogEntry(
          id: 'a',
          foodId: 'gone',
          grams: 100,
          at: DateTime(2026, 12, 30, 9),
        ),
      ],
      table: catalog.table,
      now: DateTime(2026, 12, 30, 12),
    );
    expect(day.isEmpty, isTrue);
  });

  testWidgets('searching and pressing + logs the food at 100 g',
      (WidgetTester tester) async {
    final MemoryMealLogStore store = MemoryMealLogStore();
    await tester.pumpWidget(_app(MealLogScreen(
      memberId: 'm1',
      catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
      exclusions: MemoryFoodExclusionStore(),
      store: store,
    )));
    await _settle(tester);

    await tester.enterText(find.byType(TextField).first, 'koshary');
    await _settle(tester);
    expect(find.text('كشري'), findsOneWidget);

    await tester.tap(find.byKey(const Key('log-eg-002')));
    await _settle(tester);

    final List<MealLogEntry> rows = await store.read('m1');
    expect(rows, hasLength(1));
    expect(rows.single.foodId, 'eg-002');
    expect(rows.single.grams, 100);
    expect(find.textContaining('133.6'), findsWidgets);
  });

  testWidgets('a typed weight is the weight that gets logged',
      (WidgetTester tester) async {
    final MemoryMealLogStore store = MemoryMealLogStore();
    await tester.pumpWidget(_app(MealLogScreen(
      memberId: 'm1',
      catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
      exclusions: MemoryFoodExclusionStore(),
      store: store,
    )));
    await _settle(tester);

    await tester.enterText(find.byType(TextField).first, 'فول');
    await tester.enterText(find.byType(TextField).last, '250');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('log-eg-001')));
    await _settle(tester);

    final List<MealLogEntry> rows = await store.read('m1');
    expect(rows.single.grams, 250);
    // 110 * 2.5 = 275
    expect(find.textContaining('275'), findsWidgets);
  });

  testWidgets('a logged row can be taken back off the day',
      (WidgetTester tester) async {
    final MemoryMealLogStore store = MemoryMealLogStore();
    await store.add(
      'm1',
      MealLogEntry(
        id: 'x1',
        foodId: 'eg-001',
        grams: 100,
        at: DateTime.now(),
      ),
    );
    await tester.pumpWidget(_app(MealLogScreen(
      memberId: 'm1',
      catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
      exclusions: MemoryFoodExclusionStore(),
      store: store,
    )));
    await _settle(tester);
    expect(find.byKey(const Key('remove-x1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('remove-x1')));
    await _settle(tester);

    expect(await store.read('m1'), isEmpty);
    expect(find.textContaining('مفيش حاجة مسجّلة النهاردة'), findsOneWidget);
  });
}

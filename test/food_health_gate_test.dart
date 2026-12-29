// A recorded health condition stops the automatic plan.
//
// The plan is arithmetic over a food table. It cannot answer for diabetes,
// blood pressure, a pregnancy or a kidney, so a member who wrote any of them
// into his intake gets a specialist's door instead of a day of meals, and the
// table itself keeps working.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/food/food_catalog.dart';
import 'package:gym_reach/features/food/food_exclusions.dart';
import 'package:gym_reach/features/food/food_search_screen.dart';
import 'package:gym_reach/features/food/health_gate.dart';
import 'package:gym_reach/features/food/meal_plan_screen.dart';
import 'package:gym_reach/models/nutrition_follow_up.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _fixture = '''
{"version":1,"builtFrom":"test","license":"test","items":[
{"id":"eg-001","name":"فول مدمس","synonyms":["فول"],"category":"legume","categoryName":"بقوليات",
 "per100":{"kcal":110,"protein":7.6,"fat":0.4,"carb":19.6,"fiber":5.4},
 "measures":[{"label":"طبق صغير","grams":170}],
 "source":{"kind":"usda_sr_legacy","id":"173757","credit":"USDA"}},
{"id":"eg-002","name":"زبادي كامل الدسم","synonyms":["روب"],"category":"dairy","categoryName":"ألبان وبيض",
 "per100":{"kcal":61,"protein":3.5,"fat":3.3,"carb":4.7,"fiber":0},
 "measures":[{"label":"علبة","grams":170}],
 "source":{"kind":"usda_sr_legacy","id":"170886","credit":"USDA"}},
{"id":"eg-003","name":"كشري","synonyms":["كشري مصري"],"category":"dish","categoryName":"أطباق مصرية",
 "per100":{"kcal":133.6,"protein":4.2,"fat":3.2,"carb":22.3,"fiber":1.9},
 "measures":[{"label":"طبق وسط","grams":350}],
 "source":{"kind":"computed","id":"recipe-1","credit":"محسوب",
   "recipe":[{"fdcId":"168879","grams":60,"cookedGrams":168,"name":"Rice"}]}},
{"id":"eg-004","name":"عيش بلدي","synonyms":["عيش"],"category":"grain","categoryName":"حبوب وخبز",
 "per100":{"kcal":265,"protein":8.9,"fat":1.2,"carb":55,"fiber":2.3},
 "measures":[{"label":"رغيف","grams":90}],
 "source":{"kind":"usda_sr_legacy","id":"18060","credit":"USDA"}},
{"id":"eg-005","name":"طماطم","synonyms":["بندورة"],"category":"vegetable","categoryName":"خضار",
 "per100":{"kcal":18,"protein":0.9,"fat":0.2,"carb":3.9,"fiber":1.2},
 "measures":[{"label":"حبة وسط","grams":123}],
 "source":{"kind":"usda_sr_legacy","id":"170457","credit":"USDA"}},
{"id":"eg-006","name":"لحمة مفرومة","synonyms":["مفروم"],"category":"meat","categoryName":"لحوم ودواجن",
 "per100":{"kcal":176,"protein":20,"fat":10,"carb":0,"fiber":0},
 "measures":[{"label":"قطعة","grams":120}],
 "source":{"kind":"usda_sr_legacy","id":"174032","credit":"USDA"}},
{"id":"eg-007","name":"موز","synonyms":["موز بلدي"],"category":"fruit","categoryName":"فواكه",
 "per100":{"kcal":89,"protein":1.1,"fat":0.3,"carb":22.8,"fiber":2.6},
 "measures":[{"label":"حبة وسط","grams":118}],
 "source":{"kind":"usda_sr_legacy","id":"173944","credit":"USDA"}}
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

MealPlanScreen _plan({
  required List<String> conditions,
  ApiClient? api,
}) =>
    MealPlanScreen(
      catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
      exclusions: MemoryFoodExclusionStore(),
      conditions: Future<List<String>>.value(conditions),
      api: api,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('conditionsOf', () {
    test('no intake is no conditions', () {
      expect(conditionsOf(null), isEmpty);
      expect(needsSpecialist(const <String>[]), isFalse);
    });

    test('ticked conditions and the free-text box are both kept', () {
      final IntakeForm form = IntakeForm(
        memberId: 'm1',
        memberName: 'محمد',
        sex: 'male',
        heightCm: 175,
        weightKg: 86,
        ageYears: 28,
        opened: true,
        submitted: true,
        conditions: const <String>['سكر', 'ضغط'],
        otherCondition: 'أنيميا',
      );
      expect(conditionsOf(form), <String>['سكر', 'ضغط', 'أنيميا']);
      expect(needsSpecialist(conditionsOf(form)), isTrue);
    });

    test('a blank free-text box adds nothing', () {
      final IntakeForm form = IntakeForm(
        memberId: 'm1',
        memberName: 'محمد',
        sex: 'male',
        heightCm: 175,
        weightKg: 86,
        ageYears: 28,
        opened: true,
        submitted: true,
        conditions: const <String>['ضغط'],
        otherCondition: '   ',
      );
      expect(conditionsOf(form), <String>['ضغط']);
    });
  });

  test('the gate reads what the member actually submitted', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final String memberId = (await api.currentMember()).id;

    // Before any subscription there is no intake, so no condition and no
    // reason to block the plan.
    expect(await loadRecordedConditions(api), isEmpty);

    await api.subscribeToNutrition('n-sara');
    final IntakeForm opened = await api.openIntake(memberId);
    await api.submitIntake(
      opened.copyWith(
        conditions: const <String>['سكر', 'ضغط'],
        otherCondition: 'أنيميا',
      ),
      as: Actor.member,
    );

    expect(await loadRecordedConditions(api), <String>['سكر', 'ضغط', 'أنيميا']);
  });

  testWidgets('with no condition the plan is built as before',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_plan(conditions: const <String>[])));
    await tester.pumpAndSettle();

    expect(find.text('هدف السعرات'), findsOneWidget);
    expect(find.text('فطار'), findsOneWidget);
    expect(find.byKey(const Key('plan-blocked-title')), findsNothing);
  });

  testWidgets('one condition stops the plan and shows the door',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(
      _plan(
        conditions: const <String>['سكر'],
        api: MockApiClient(latency: Duration.zero),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plan-blocked-title')), findsOneWidget);
    // The explicit line, not the general one: the plan is not suitable for
    // this member, and a specialist sets it.
    final String body = tester
        .widget<Text>(find.byKey(const Key('plan-blocked-body')))
        .data!;
    expect(body, contains('مش مناسبة لحالتك'));
    expect(body, contains('أخصائي'));
    // No day of meals is printed.
    expect(find.text('هدف السعرات'), findsNothing);
    expect(find.text('فطار'), findsNothing);
    expect(find.text('سكر'), findsOneWidget);
    expect(find.text('كلّم أخصائي تغذية'), findsOneWidget);
  });

  testWidgets('more than one condition lists every one of them',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(
      _plan(
        conditions: const <String>['سكر', 'ضغط', 'مشاكل في الكلى'],
        api: MockApiClient(latency: Duration.zero),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('plan-blocked-title')), findsOneWidget);
    expect(find.text('سكر'), findsOneWidget);
    expect(find.text('ضغط'), findsOneWidget);
    expect(find.text('مشاكل في الكلى'), findsOneWidget);
    expect(find.text('فطار'), findsNothing);
  });

  testWidgets('the search keeps working while the plan is blocked',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(FoodSearchScreen(
      catalog: Future<FoodCatalog>.value(FoodCatalog.parse(_fixture)),
      exclusions: MemoryFoodExclusionStore(),
    )));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'فول');
    await tester.pumpAndSettle();

    expect(find.text('فول مدمس'), findsOneWidget);
    expect(find.text('سعرة / 100 جم'), findsWidgets);
  });

  testWidgets('the search keeps working with no condition too',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(_plan(conditions: const <String>[])));
    await tester.pumpAndSettle();
    expect(find.text('فطار'), findsOneWidget);
    // And the blocked copy is nowhere on a clean intake.
    expect(find.textContaining('مش مناسبة لحالتك'), findsNothing);
  });
}

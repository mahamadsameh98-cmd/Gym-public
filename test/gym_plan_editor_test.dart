// The gym writes its own plans, and the member reads them back.
//
// The editor and the member's plans screen are the two ends of one document
// (`gyms/{gymId}/plans`). These tests drive the editor and then ask the member
// side for the same gym: a plan the gym typed is a plan a member can buy, a
// correction replaces it instead of selling it twice, and a deletion is gone.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/plans/gym_plans_source.dart';
import 'package:gym_reach/features/dashboards/gym_plan_editor_screen.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _gym = 'iron-house';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Finder _field(String key) => find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(TextField),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

Future<MockApiClient> _openEditor(
  WidgetTester tester,
  MemoryGymPlansSource source,
) async {
  final MockApiClient api =
      MockApiClient(latency: Duration.zero, plansSource: source);
  tester.view.physicalSize = const Size(430, 2200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_app(GymPlanEditorScreen(
    api: api,
    gymId: _gym,
    gymName: 'جيم الحديد',
  )));
  await _settle(tester);
  return api;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a plan the gym writes is a plan the member can buy',
      (WidgetTester tester) async {
    final MemoryGymPlansSource source = MemoryGymPlansSource();
    final MockApiClient api = await _openEditor(tester, source);

    expect(find.byKey(const Key('plan-editor-empty')), findsOneWidget);

    await tester.tap(find.byKey(const Key('plan-add')));
    await _settle(tester);
    await tester.enterText(_field('plan-name'), 'شهري عادي');
    await tester.enterText(_field('plan-price'), '500');
    await tester.tap(find.byKey(const Key('plan-save')));
    await _settle(tester);

    expect(find.text('شهري عادي'), findsOneWidget);
    expect(source.rows[_gym], hasLength(1));

    // The member's side reads the same document.
    final List<PlanOffer> offers = await api.planOffers(_gym);
    expect(offers, hasLength(1));
    expect(offers.single.plan.name, 'شهري عادي');
    expect(offers.single.price, 500);
    expect(offers.single.plan.period, PlanPeriod.monthly);
  });

  testWidgets('a corrected price replaces the plan, it does not add one',
      (WidgetTester tester) async {
    final MemoryGymPlansSource source = MemoryGymPlansSource();
    final MockApiClient api = await _openEditor(tester, source);

    await tester.tap(find.byKey(const Key('plan-add')));
    await _settle(tester);
    await tester.enterText(_field('plan-name'), 'شهري');
    await tester.enterText(_field('plan-price'), '500');
    await tester.tap(find.byKey(const Key('plan-save')));
    await _settle(tester);

    final String id = source.rows[_gym]!.single.plan.id;
    await tester.tap(find.byKey(Key('plan-edit-$id')));
    await _settle(tester);
    await tester.enterText(_field('plan-price'), '600');
    await tester.tap(find.byKey(const Key('plan-save')));
    await _settle(tester);

    expect(source.rows[_gym], hasLength(1));
    expect(source.rows[_gym]!.single.plan.id, id);
    expect(source.rows[_gym]!.single.price, 600);
    expect((await api.planOffers(_gym)).single.price, 600);
  });

  testWidgets('a deleted plan is gone from the member side too',
      (WidgetTester tester) async {
    final MemoryGymPlansSource source = MemoryGymPlansSource(<String, List<PlanOffer>>{
      _gym: <PlanOffer>[
        PlanOffer(
          plan: const Plan(
            id: 'plan-1',
            name: 'يومي',
            durationLabel: 'يوم',
            period: PlanPeriod.daily,
          ),
          price: 60,
        ),
      ],
    });
    final MockApiClient api = await _openEditor(tester, source);

    await tester.tap(find.byKey(const Key('plan-delete-plan-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('plan-delete-confirm')));
    await _settle(tester);

    expect(find.byKey(const Key('plan-editor-empty')), findsOneWidget);
    expect(await api.planOffers(_gym), isEmpty);
  });

  testWidgets('a plan with no name or no price is not written',
      (WidgetTester tester) async {
    final MemoryGymPlansSource source = MemoryGymPlansSource();
    await _openEditor(tester, source);

    await tester.tap(find.byKey(const Key('plan-add')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('plan-save')));
    await _settle(tester);
    expect(find.byKey(const Key('plan-form-error')), findsOneWidget);
    expect(find.text('اكتب اسم الخطة.'), findsOneWidget);

    await tester.enterText(_field('plan-name'), 'شهري');
    await tester.enterText(_field('plan-price'), '0');
    await tester.tap(find.byKey(const Key('plan-save')));
    await _settle(tester);
    expect(find.text('اكتب سعر أكبر من صفر.'), findsOneWidget);

    // The list price must be a discount, not a second price.
    await tester.enterText(_field('plan-price'), '500');
    await tester.enterText(_field('plan-list-price'), '400');
    await tester.tap(find.byKey(const Key('plan-save')));
    await _settle(tester);
    expect(find.text('السعر قبل الخصم لازم يبقى أكبر من السعر.'), findsOneWidget);

    expect(source.rows[_gym] ?? const <PlanOffer>[], isEmpty);
  });

  test('with no database the save is refused, not faked', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    expect(
      () => api.saveGymPlan(
        gymId: _gym,
        offer: PlanOffer(
          plan: const Plan(
            id: 'p1',
            name: 'شهري',
            durationLabel: 'شهر',
            period: PlanPeriod.monthly,
          ),
          price: 500,
        ),
      ),
      throwsA(isA<ProfileFailure>()),
    );
  });
}

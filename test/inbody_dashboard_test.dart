// The dashboard is built from the member's own saved readings, and it invents
// no target: until he sets one, the figures are shown and the goal is blank.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/member_goal_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_dashboard_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

InBodyReading _r(String id, DateTime at, double w, double fat, double muscle) =>
    InBodyReading(
      id: id,
      memberId: 'GR-1',
      at: at,
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: InBodyValue(value: w),
        InBodyField.bodyFatPercent: InBodyValue(value: fat),
        InBodyField.skeletalMuscle: InBodyValue(value: muscle),
      },
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('no readings: the dashboard says where progress starts',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: MemoryInBodyStore(),
      memberGoalStore: MemoryMemberGoalStore(),
    );
    await tester.pumpWidget(
        _app(InBodyDashboardScreen(api: api, memberId: 'GR-1')));
    await _settle(tester);
    expect(find.byKey(const Key('inbody-dashboard-empty')), findsOneWidget);
  });

  testWidgets('with readings it shows start, now, target and what is left',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MemoryInBodyStore store = MemoryInBodyStore();
    await store.add(_r('a', DateTime(2026, 10, 1), 86, 26, 33));
    await store.add(_r('b', DateTime(2026, 12, 1), 82, 22.6, 35.1));
    final MemoryMemberGoalStore goals = MemoryMemberGoalStore()
      ..rows['GR-1'] =
          const MemberGoal(targetWeight: 78, targetMuscle: 37);
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: store,
      memberGoalStore: goals,
    );

    await tester.pumpWidget(
        _app(InBodyDashboardScreen(api: api, memberId: 'GR-1')));
    await _settle(tester);

    expect(find.text('86 كجم'), findsOneWidget);
    // Now appears twice: in the goal block and in the change block.
    expect(find.text('82 كجم'), findsWidgets);
    expect(find.text('78 كجم'), findsOneWidget);
    // Muscle: 35.1 now against a target of 37, so 1.9 to add.
    expect(find.byKey(const Key('inbody-left-skeletalMuscle')), findsOneWidget);
    expect(find.text('فاضل 1.9 كجم تزوّدهم'), findsOneWidget);
    // 82 now against a target of 78: four kilos to go.
    expect(find.text('فاضل 4 كجم تنزلهم'), findsOneWidget);
    expect(find.byKey(const Key('inbody-weight-chart')), findsOneWidget);
  });

  testWidgets('a goal he has not set is shown as unset, never filled in',
      (WidgetTester tester) async {
    final MemoryInBodyStore store = MemoryInBodyStore();
    await store.add(_r('a', DateTime(2026, 12, 1), 82, 22.6, 35.1));
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      inBodyStore: store,
      memberGoalStore: MemoryMemberGoalStore(),
    );
    await tester.pumpWidget(
        _app(InBodyDashboardScreen(api: api, memberId: 'GR-1')));
    await _settle(tester);
    expect(find.text('حدد هدفك'), findsOneWidget);
    expect(find.byKey(const Key('inbody-weight-left')), findsNothing);
  });
}

// Body analytics reads the member's confirmed readings and nothing else.
//
// The faults this guards, all of them things a chart makes easy: a point
// outside the chosen window leaking into the line, a metric with one reading
// drawn as if it had a trend, a field the sheet did not print being treated as
// zero, and a change computed against a reading that never existed.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/body_analytics_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

InBodyReading _reading(
  String id,
  DateTime at, {
  double? weight,
  double? fat,
  double? muscle,
}) {
  final Map<InBodyField, InBodyValue> values = <InBodyField, InBodyValue>{};
  if (weight != null) {
    values[InBodyField.weight] = InBodyValue(value: weight);
  }
  if (fat != null) {
    values[InBodyField.bodyFatPercent] = InBodyValue(value: fat);
  }
  if (muscle != null) {
    values[InBodyField.skeletalMuscle] = InBodyValue(value: muscle);
  }
  return InBodyReading(id: id, memberId: 'm-1', at: at, values: values);
}

Future<void> _pump(WidgetTester tester, ApiLike api) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: BodyAnalyticsScreen(api: api, memberId: 'm-1'),
    ),
  ));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

typedef ApiLike = MockApiClient;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a point outside the window is not in the line', () {
    final DateTime now = DateTime(2026, 12, 22);
    final List<InBodyReading> rows = <InBodyReading>[
      _reading('a', now.subtract(const Duration(days: 200)), weight: 90),
      _reading('b', now.subtract(const Duration(days: 20)), weight: 86),
      _reading('c', now.subtract(const Duration(days: 2)), weight: 84),
    ];

    final List<BodyPoint> threeMonths = pointsFor(
        rows, InBodyField.weight, BodyRange.months3, now);
    expect(threeMonths.map((BodyPoint p) => p.value), <double>[86, 84]);

    final List<BodyPoint> all =
        pointsFor(rows, InBodyField.weight, BodyRange.all, now);
    expect(all.length, 3);
  });

  test('a field the sheet did not print is skipped, not counted as zero', () {
    final DateTime now = DateTime(2026, 12, 22);
    final List<InBodyReading> rows = <InBodyReading>[
      _reading('a', now.subtract(const Duration(days: 30)), weight: 90),
      _reading('b', now.subtract(const Duration(days: 3)), weight: 88),
    ];

    expect(
      pointsFor(rows, InBodyField.bodyFatPercent, BodyRange.year, now),
      isEmpty,
    );
  });

  test('the change is against the reading before it, and there is none for '
      'the first', () {
    final List<BodyPoint> points = <BodyPoint>[
      BodyPoint(DateTime(2026, 11, 1), 90),
      BodyPoint(DateTime(2026, 11, 20), 88.5),
    ];
    expect(changeAt(points, 0), isNull);
    expect(changeAt(points, 1), closeTo(-1.5, 0.001));
  });

  testWidgets('with no readings the screen says so instead of drawing',
      (WidgetTester tester) async {
    await _pump(tester, MockApiClient(latency: Duration.zero));

    expect(find.byKey(const Key('body-analytics-empty')), findsOneWidget);
    expect(find.byKey(const Key('body-chart-weight')), findsNothing);
  });

  testWidgets('one reading gets a number and a sentence, not a trend line',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.saveInBodyReading(_reading(
      'r1',
      DateTime.now().subtract(const Duration(days: 2)),
      weight: 84.5,
      fat: 21,
      muscle: 35.2,
    ));
    await _pump(tester, api);

    expect(find.byKey(const Key('body-latest-weight')), findsOneWidget);
    expect(find.byKey(const Key('body-chart-weight')), findsNothing);
    expect(find.byKey(const Key('body-one-weight')), findsOneWidget);
  });

  testWidgets('two readings draw a line and the change', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final DateTime now = DateTime.now();
    await api.saveInBodyReading(
        _reading('r1', now.subtract(const Duration(days: 40)), weight: 88));
    await api.saveInBodyReading(
        _reading('r2', now.subtract(const Duration(days: 5)), weight: 86));
    await _pump(tester, api);

    expect(find.byKey(const Key('body-chart-weight')), findsOneWidget);
    expect(find.byKey(const Key('body-change-weight')), findsOneWidget);
    expect(find.byKey(const Key('body-range-weight')), findsOneWidget);
    // 40 days back is outside the default three-month window? It is inside, so
    // the line has both points and the change reads as a fall of 2.
    expect(find.textContaining('قل 2'), findsOneWidget);
  });

  testWidgets('the range chips change what the chart covers', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final DateTime now = DateTime.now();
    await api.saveInBodyReading(
        _reading('r1', now.subtract(const Duration(days: 200)), weight: 90));
    await api.saveInBodyReading(
        _reading('r2', now.subtract(const Duration(days: 5)), weight: 86));
    await _pump(tester, api);

    // The default window is three months, and the old reading is two hundred
    // days back: one point in it, so no line and the sentence that says why.
    expect(find.byKey(const Key('body-chart-weight')), findsNothing);
    expect(find.byKey(const Key('body-one-weight')), findsOneWidget);

    // A year brings the old reading in, so the line has two points.
    await tester.tap(find.byKey(const Key('body-range-year')));
    await tester.pump();
    expect(find.byKey(const Key('body-chart-weight')), findsOneWidget);

    // A month drops it again.
    await tester.tap(find.byKey(const Key('body-range-month1')));
    await tester.pump();
    expect(find.byKey(const Key('body-chart-weight')), findsNothing);

    // All time is the same two points here.
    await tester.tap(find.byKey(const Key('body-range-all')));
    await tester.pump();
    expect(find.byKey(const Key('body-chart-weight')), findsOneWidget);
  });
}

// Two reports side by side.
//
// The fault this guards is the one every comparison screen makes: a number the
// newer report did not print being shown as a fall to zero, and a change
// computed against a value that was never measured.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/compare_reports_screen.dart';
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

Future<void> _pump(WidgetTester tester, MockApiClient api) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: CompareReportsScreen(api: api, memberId: 'm-1'),
    ),
  ));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a number in both reports has a change, one in only one has none', () {
    final List<CompareRow> rows = compareReadings(
      _reading('a', DateTime(2026, 11, 1), weight: 88, fat: 24),
      _reading('b', DateTime(2026, 12, 1), weight: 85.5, muscle: 35),
    );

    final CompareRow weight =
        rows.firstWhere((CompareRow r) => r.field == InBodyField.weight);
    expect(weight.change, closeTo(-2.5, 0.001));

    final CompareRow fat =
        rows.firstWhere((CompareRow r) => r.field == InBodyField.bodyFatPercent);
    expect(fat.onlyOlder, isTrue);
    expect(fat.change, isNull);

    final CompareRow muscle =
        rows.firstWhere((CompareRow r) => r.field == InBodyField.skeletalMuscle);
    expect(muscle.onlyNewer, isTrue);
    expect(muscle.change, isNull);
  });

  test('a field neither report printed is not a row at all', () {
    final List<CompareRow> rows = compareReadings(
      _reading('a', DateTime(2026, 11, 1), weight: 88),
      _reading('b', DateTime(2026, 12, 1), weight: 85.5),
    );
    expect(rows.length, 1);
    expect(rows.single.field, InBodyField.weight);
  });

  testWidgets('one reading says what is missing rather than comparing it',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.saveInBodyReading(_reading('r1', DateTime.now(), weight: 85));
    await _pump(tester, api);

    expect(find.byKey(const Key('compare-needs-two')), findsOneWidget);
    expect(find.byKey(const Key('compare-table')), findsNothing);
  });

  testWidgets('two readings compare, and the same one twice says so',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final DateTime now = DateTime.now();
    await api.saveInBodyReading(
        _reading('r1', now.subtract(const Duration(days: 30)), weight: 88, fat: 24));
    await api.saveInBodyReading(
        _reading('r2', now.subtract(const Duration(days: 2)), weight: 85.5, fat: 22));

    await _pump(tester, api);
    expect(find.byKey(const Key('compare-table')), findsOneWidget);
    expect(find.byKey(const Key('compare-change-weight')), findsOneWidget);

    // Picking the same reading on both sides is a state with an answer, not a
    // table of zeroes.
    await tester.tap(find.byKey(const Key('compare-pick-older')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compare-option-r2')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('compare-same')), findsOneWidget);
    expect(find.byKey(const Key('compare-table')), findsNothing);
  });
}

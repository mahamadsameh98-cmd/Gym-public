// The gym's attendance, as a calendar rather than a number.
//
// Two faults this guards: a visit filed under the wrong month, and a gap on the
// grid being read as something other than a day he did not go. Every mark comes
// from a visit record; nothing is inferred.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/attendance_history_screen.dart';
import 'package:gym_reach/models/visit.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Visit _visit(String id, DateTime at) => Visit(
      id: id,
      memberId: 'm-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      startedAt: at,
      minutes: 55,
    );

/// The bidi marks the app wraps numbers in are not part of the number.
String _plain(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

Future<void> _pump(WidgetTester tester, MockApiClient api) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: AttendanceHistoryScreen(api: api, memberId: 'm-1'),
    ),
  ));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a month holds its own visits and no other', () {
    final List<Visit> all = <Visit>[
      _visit('a', DateTime(2026, 11, 30)),
      _visit('b', DateTime(2026, 12, 1)),
      _visit('c', DateTime(2026, 12, 20)),
      _visit('d', DateTime(2025, 12, 20)),
    ];

    final List<Visit> december =
        visitsInMonth(all, DateTime(2026, 12, 1));
    expect(december.length, 2);
    // Newest first, so the list reads the way the calendar does.
    expect(december.first.id, 'c');
  });

  testWidgets('the month count is the visits in that month, and its days are '
      'marked', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Visit> seeded = await api.visits('m-1');
    final DateTime now = DateTime.now();
    final int thisMonth = seeded
        .where((Visit v) =>
            v.startedAt.year == now.year && v.startedAt.month == now.month)
        .length;

    await _pump(tester, api);

    final Text count =
        tester.widget<Text>(find.byKey(const Key('attendance-month-count')));
    expect(_plain(count.data!), '$thisMonth');

    // Every day with a visit in this month is marked, and it is the same days
    // the records say.
    for (final Visit v in seeded.where((Visit v) =>
        v.startedAt.year == now.year && v.startedAt.month == now.month)) {
      expect(find.byKey(Key('attendance-day-${v.startedAt.day}')),
          findsOneWidget);
    }
  });

  testWidgets('a month with nothing in it says so', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Visit> seeded = await api.visits('m-1');
    // A month the records say nothing about, found rather than assumed: the
    // demo data has history, so "two months back" is not necessarily empty.
    DateTime cursor = DateTime(DateTime.now().year, DateTime.now().month);
    int steps = 0;
    while (steps < 24 &&
        seeded.any((Visit v) =>
            v.startedAt.year == cursor.year &&
            v.startedAt.month == cursor.month)) {
      cursor = DateTime(cursor.year, cursor.month - 1);
      steps++;
    }
    expect(steps, lessThan(24), reason: 'no empty month to test against');

    await _pump(tester, api);
    for (int i = 0; i < steps; i++) {
      await tester.tap(find.byKey(const Key('attendance-prev')));
      await tester.pump();
    }

    // The message is under the calendar, so the list has to be scrolled to it:
    // a lazy list does not build what is off screen, and a test that looks
    // without scrolling would call a present message absent.
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();

    expect(find.byKey(const Key('attendance-empty-month')), findsOneWidget);
    expect(find.byKey(const Key('attendance-list')), findsNothing);
  });

  testWidgets('the forward arrow stops at this month', (
    WidgetTester tester,
  ) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await _pump(tester, api);

    final IconButton next =
        tester.widget<IconButton>(find.byKey(const Key('attendance-next')));
    // A month that has not happened holds nothing, so the door is shut rather
    // than opening on an empty page.
    expect(next.onPressed, isNull);
  });
}

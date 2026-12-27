// One fact, one number.
//
// The bug this guards: the coach's stat row said "3 متابعات مطلوبة" while the
// section under it showed two cards, and the day count was printed twice (stat
// tile and section title). A coach who reads 3 and sees 2 stops trusting both.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/models/dashboard.dart';
import 'package:gym_reach/models/provider_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

Future<ProviderDashboard> _pumpCoach(WidgetTester tester) async {
  final MockApiClient api = MockApiClient(latency: Duration.zero);
  final ProviderDashboard d = await api.providerDashboard('c-ahmed');
  await tester.pumpWidget(_harness(ProviderDashboardScreen(api: api)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return d;
}

void main() {
  testWidgets('the attention number is the number of cards in the section',
      (WidgetTester tester) async {
    final ProviderDashboard d = await _pumpCoach(tester);

    // The tile counts the cards in the section below it, and the old word for
    // a second, different tally is gone.
    expect(find.text('متابعات مطلوبة'), findsNothing);
    expect(find.text('محتاج انتباهك'), findsWidgets);
    expect(find.text('${d.alerts.length}'), findsWidgets);
    expect(find.text('${d.actionCount}'), findsNothing);

    // Scroll to each card in turn: the number on the tile is the number of
    // cards in the section. Dragging to the card instead of by a fixed number
    // of pixels, because the section now sits under a taller dashboard.
    for (final DashboardAlert a in d.alerts) {
      await tester.dragUntilVisible(
        find.text(a.title),
        find.byType(ListView).first,
        const Offset(0, -180),
      );
      await tester.pump();
      expect(find.text(a.title), findsOneWidget);
    }
  });

  testWidgets(
      'coach opens with no appointments figure, since there are none',
      (WidgetTester tester) async {
    await _pumpCoach(tester);

    expect(tester.takeException(), isNull);
    // Appointments are gone, so there is no sessions figure and no sessions
    // section to count. A coach opens on the same figures as everyone else.
    expect(find.text('حصص مؤكدة'), findsNothing);
    expect(find.textContaining('حصص النهاردة'), findsNothing);
    expect(find.textContaining(RegExp(r'^\d+ حصص?$')), findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/loyalty/gym_points_rules_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a fresh gym starts with points off and no example numbers',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: const GymPointsRulesScreen(gymId: 'fresh-gym'),
      ),
    ));
    await tester.pumpAndSettle();
    final List<Switch> switches =
        tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(switches, hasLength(1));
    expect(switches.single.value, isFalse);
    expect(find.text('عدد النقاط للحصة'), findsNothing);
    expect(find.text('سعر المكافأة بالنقاط'), findsNothing);
    expect(find.text('10'), findsNothing);
    expect(find.text('100'), findsNothing);
    expect(find.text('احفظ القواعد'), findsOneWidget);
  });
}

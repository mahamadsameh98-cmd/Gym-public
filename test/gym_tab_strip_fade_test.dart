// The tab strip is wider than a 360 phone, so the edge fades instead of
// slicing a tab through its word. Shortening «الاشتراكات» to fit would be the
// wrong fix: the word is right and the phone is narrow.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/dashboards/gym_tabs.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Future<void> _pump(WidgetTester tester, List<GymTab> tabs) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext _, Widget? child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: Scaffold(
        body: GymTabStrip(
          tabs: tabs,
          current: tabs.first,
          onSelect: (_) {},
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  // The strip measures itself one frame after it is built.
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a strip wider than the phone fades at the edge', (tester) async {
    await _pump(tester, GymTab.values);
    expect(find.byKey(const Key('gym-tab-strip-fade')), findsOneWidget);
    // The labels are the words the tabs are, not shortened versions of them.
    expect(find.text('الاشتراكات'), findsOneWidget);
    expect(find.text('الخطط'), findsOneWidget);
  });

  testWidgets('a strip that fits needs no fade', (tester) async {
    await _pump(tester, <GymTab>[GymTab.home, GymTab.plans]);
    expect(find.byKey(const Key('gym-tab-strip-fade')), findsNothing);
  });
}

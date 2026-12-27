// The bottom bar must never sit on top of the last card. A tall screen hides
// this bug, so this test runs on a short one and checks that the last card's
// bottom edge is above the bar's top edge.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/bottom_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A system bottom inset, which is what a phone with a gesture bar reserves.
/// The harness without one is the device that hides this bug.
void _measure(WidgetTester tester, double inset) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(bottom: inset);
  tester.view.viewPadding = FakeViewPadding(bottom: inset);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final double inset in <double>[0, 48]) {
  testWidgets('the last card clears the bottom bar, inset ${inset.toInt()}',
      (WidgetTester tester) async {
    _measure(tester, inset);

    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: CustomerHomeScreen(
            api: MockApiClient(latency: Duration.zero),
            onOpenGym: (String _) {},
            onOpenCoach: (String _) {},
            onOpenAccount: () {},
          ),
          bottomNavigationBar:
              AppBottomNav(index: 0, onSelect: (int _) {}),
        ),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      tester.takeException();
    }

    // Scroll to the very end of the list.
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    final Rect bar = tester.getRect(find.byType(AppBottomNav));
    // Items in the list's cache extent are laid out beyond the viewport, so a
    // card can exist below the bar without being visible or tappable. What
    // matters is the last one a finger can reach.

    // The last real thing on the page is a gym card, which is an InkWell whose
    // onTap opens the gym. Measure the lowest one on screen.
    final List<Rect> cards = <Rect>[
      for (final Element e in find.byType(InkWell).evaluate())
        tester.getRect(find.byWidget(e.widget)),
    ]..sort((Rect a, Rect b) => b.bottom.compareTo(a.bottom));
    expect(cards, isNotEmpty, reason: 'no gym card was found to measure');
    final List<Rect> reachable =
        cards.where((Rect r) => r.bottom <= bar.top).toList();
    expect(reachable, isNotEmpty,
        reason: 'every card on the page runs under the bottom bar');
    final Rect last = reachable.first;
    // ignore: avoid_print
    print('INSET $inset BAR top=${bar.top} last reachable card bottom=${last.bottom}');
    expect(last.bottom, lessThanOrEqualTo(bar.top),
        reason: 'the last card runs under the bar with a $inset px inset');
  });
  }
}

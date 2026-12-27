import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/widgets/branch_card.dart';
import 'package:gym_reach/features/gyms/gyms_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('One gym identity and a count matching its rendered branches',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        builder: (_, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: GymsScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();
    final input = find.byType(TextFormField);
    await tester.enterText(input, 'not-a-gym-15981');
    await tester.pumpAndSettle();
    expect(find.text('مفيش جيم بالاسم ده. جرّب اسم تاني.'), findsOneWidget);
    await tester.enterText(input, 'أيرون');
    await tester.pumpAndSettle();
    await tester.tap(find.text('أيرون هاوس'));
    await tester.pumpAndSettle();
    expect(find.text('أيرون هاوس'), findsOneWidget);
    // The count beside the heading carries its noun, not a bare number.
    expect(find.text('2 فرعين'), findsOneWidget);
    // The page is longer than the screen, and a sliver list builds nothing
    // nobody scrolled to, so the cards are reached by scrolling to them.
    final Finder page = find.byType(Scrollable).first;
    for (int i = 0; i < 8 && find.byType(BranchCard).evaluate().isEmpty; i++) {
      await tester.drag(page, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(find.byType(BranchCard), findsNWidgets(2));
    // The profile has no in-page back control: the way out is the system back,
    // which is what a member presses, so that is what the test presses.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(input, findsOneWidget);
  });
}

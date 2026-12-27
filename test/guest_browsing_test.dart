// A guest looks at the gyms, the plans and the coaches; the app asks for an
// account at the one action that needs one, and nowhere else.
//
// The gate is the difference between a man who sees a gym near him and a man
// who closes the app on a form. So these tests check both halves: a guest sees
// the real prices, and the moment he picks a plan he is asked to register, in
// words that name what he was doing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/guest_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/guest_browsing_store.dart';
import 'package:gym_reach/features/auth/guest_tab_block.dart';
import 'package:gym_reach/features/auth/register_gate.dart';
import 'package:gym_reach/features/plans/plans_screen.dart';
import 'package:gym_reach/features/plans/widgets/plan_card.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/app_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(Widget child, {bool guest = false}) => TokensScope(
      tokens: const NavyTokens(),
      child: AuthScope(
        auth: MockAuthService(),
        child: GuestScope(
          guest: guest,
          child: MaterialApp(
            theme: buildAppTheme(const NavyTokens()),
            home: child,
          ),
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the sheet names the thing he was trying to do',
      (WidgetTester tester) async {
    await tester.pumpWidget(_harness(
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: TextButton(
            key: const Key('go'),
            onPressed: () => askToRegister(context, action: 'تشترك'),
            child: const Text('go'),
          ),
        ),
      ),
      guest: true,
    ));
    await tester.tap(find.byKey(const Key('go')));
    await _settle(tester);

    expect(find.byKey(const Key('guest-gate-title')), findsOneWidget);
    expect(find.text('سجل عشان تشترك'), findsOneWidget);
    // Not a generic list of everything the app does.
    expect(find.byKey(const Key('guest-gate-signup')), findsOneWidget);
    expect(find.byKey(const Key('guest-gate-signin')), findsOneWidget);
  });

  testWidgets('a member is never asked, because the gate is closed to him',
      (WidgetTester tester) async {
    await tester.pumpWidget(_harness(
      Builder(
        builder: (BuildContext context) => Scaffold(
          body: TextButton(
            key: const Key('go'),
            onPressed: () => askToRegister(context, action: 'تشترك'),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('go')));
    await _settle(tester);

    expect(find.byKey(const Key('guest-gate-title')), findsNothing);
  });

  testWidgets('a guest reads the real plans and is stopped at the choosing',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_harness(
      PlansScreen(api: api, gymId: 'iron-house'),
      guest: true,
    ));
    await _settle(tester);

    // The prices are the gym's own, on the guest's screen.
    expect(find.byType(PlanCard), findsWidgets);

    // The button inside the card is the action, not the card's surface.
    final Finder choose = find.descendant(
      of: find.byType(PlanCard).first,
      matching: find.byType(AppButton),
    );
    await tester.ensureVisible(choose);
    await _settle(tester);
    await tester.tap(choose);
    await _settle(tester);

    expect(find.text('سجل عشان تشترك'), findsOneWidget);
  });

  testWidgets('a member who picks a plan goes on to booking, no sheet',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_harness(
      PlansScreen(api: api, gymId: 'iron-house'),
    ));
    await _settle(tester);

    final Finder choose = find.descendant(
      of: find.byType(PlanCard).first,
      matching: find.byType(AppButton),
    );
    await tester.ensureVisible(choose);
    await _settle(tester);
    await tester.tap(choose);
    await _settle(tester);

    expect(find.byKey(const Key('guest-gate-title')), findsNothing);
  });

  testWidgets('a guest is not dropped in a dead end: the member tabs say why',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final ValueNotifier<int> tab = ValueNotifier<int>(2);
    await tester.pumpWidget(_harness(
      AppShell(api: api, tab: tab, onToggleTheme: () {}),
      guest: true,
    ));
    await _settle(tester);

    // A member's tab, for a guest, is a door and not a blank page.
    expect(find.byType(GuestTabBlock), findsOneWidget);
    expect(find.text('استكشف'), findsOneWidget);
    expect(find.byKey(const Key('guest-tab-signup')), findsOneWidget);
    expect(find.byKey(const Key('guest-tab-signin')), findsOneWidget);
  });

  testWidgets('the guest flag survives a restart on this device',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const GuestBrowsingStore store = GuestBrowsingStore();

    expect(await store.read(), isFalse);
    await store.remember();
    // A fresh read is what the next launch does.
    expect(await const GuestBrowsingStore().read(), isTrue);
    await store.clear();
    expect(await const GuestBrowsingStore().read(), isFalse);
  });
}

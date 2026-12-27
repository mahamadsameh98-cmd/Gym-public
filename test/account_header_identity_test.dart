import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/member_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/account/account_screen.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The header of «حسابي» is the first thing a member sees about himself. It has
/// to be him, never the demo record the app was built on.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a real account gets its own name and its own code', () async {
    final MemoryMemberStore store = MemoryMemberStore();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, memberStore: store);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);

    // The order the app uses: the session arrives, then the api is told whose
    // account it is (app.dart does exactly this before the shell builds).
    final session = await auth.signUp(
      email: 'mona@example.com',
      password: 'Correct-Horse-9',
      name: 'منى عبد الله',
      area: 'المعادي',
      city: 'القاهرة',
    );
    await api.setActiveAccount(session.email, name: session.name);
    final Member mine = await api.currentMember();

    expect(mine.name, 'منى عبد الله');
    expect(mine.memberCode, isNot('GR-4821-77'),
        reason: 'the demo record\'s code is not hers');
    expect(mine.id, isNot('m-demo'));
  });

  testWidgets('the header shows the signed-in member, not the demo record',
      (WidgetTester tester) async {
    final MemoryMemberStore store = MemoryMemberStore();
    final MockApiClient api =
        MockApiClient(latency: Duration.zero, memberStore: store);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    final session = await auth.signUp(
      email: 'mona@example.com',
      password: 'Correct-Horse-9',
      name: 'منى عبد الله',
      area: 'المعادي',
      city: 'القاهرة',
    );
    await api.setActiveAccount(session.email, name: session.name);

    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: AuthScope(
        auth: auth,
        child: MaterialApp(
          theme: buildAppTheme(tokens),
          builder: (BuildContext _, Widget? child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: AccountScreen(api: api, onToggleTheme: () {}),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('منى عبد الله'), findsWidgets);
    expect(find.text('طارق سليم'), findsNothing);
    expect(find.text('GR-4821-77'), findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/onboarding_store.dart';
import 'package:gym_reach/data/referral_store.dart';
import 'package:gym_reach/features/onboarding/onboarding_flow.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> pump(
    WidgetTester tester,
    OnboardingStore store,
    MockAuthService auth,
  ) async {
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: OnboardingReferralScreen(auth: auth, store: store),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('the referral step can be skipped, and a skip stores nothing',
      (WidgetTester tester) async {
    final OnboardingStore store = OnboardingStore();
    await pump(tester, store, MockAuthService(latency: Duration.zero));
    expect(find.byKey(const Key('onboarding-skip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(await store.isDone(), isTrue);
  });

  testWidgets('a code nobody knows is refused, with the reason, and the flow waits',
      (WidgetTester tester) async {
    final OnboardingStore store = OnboardingStore();
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      name: 'Mohamed',
      email: 'mo@example.com',
      password: 'password123',
      city: 'Cairo',
      area: 'Nasr City',
    );
    await pump(tester, store, auth);

    await tester.enterText(
        find.byKey(const Key('referral-field')), 'GR-AAAAAAAA');
    await tester.tap(find.byKey(const Key('referral-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('referral-note')), findsOneWidget);
    // He is not thrown out of the flow: the screen is still here, and the
    // account is not marked done with a code that was refused.
    expect(find.byKey(const Key('referral-field')), findsOneWidget);
    expect(await store.isDone(), isFalse);
  });

  test('a late code is accepted once, and not for yourself', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final ReferralStore store = ReferralStore();
    final String inviterCode = await store.codeFor('friend@example.com');
    await store.applyLate('mo@example.com', inviterCode);
    // A second code on the same account is refused.
    await expectLater(
      store.applyLate('mo@example.com', inviterCode),
      throwsA(isA<AuthFailure>()),
    );
    // And nobody invites himself.
    final String own = await store.codeFor('solo@example.com');
    await expectLater(
      store.applyLate('solo@example.com', own),
      throwsA(isA<AuthFailure>()),
    );
  });
}

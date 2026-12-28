// What he types at sign-up is kept, and the governorate is his to fill.
//
// Three complaints from one voice note, all of them the same shape: the form
// collected something and the account did not keep it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/auth/sign_up_screen.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStore implements SessionStore {
  Session? saved;
  final Map<String, StoredAccount> accounts = <String, StoredAccount>{};

  @override
  Future<Session?> read() async => saved;

  @override
  Future<void> write(Session session) async => saved = session;

  @override
  Future<void> clear() async => saved = null;

  @override
  Future<Map<String, StoredAccount>> readAccounts() async => accounts;

  @override
  Future<void> writeAccount(StoredAccount account) async =>
      accounts[account.email.toLowerCase()] = account;

  @override
  Future<void> removeAccount(String email) async =>
      accounts.remove(email.trim().toLowerCase());
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the governorate starts empty, and the name and phone are kept',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: _MemoryStore());

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: SignUpScreen(auth: auth, api: api),
      ),
    ));
    await tester.pump();

    // The governorate is not pre-filled with Cairo.
    expect(find.text('القاهرة'), findsNothing);

    await tester.enterText(find.byKey(const Key('signup-name')), 'محمد سامح');
    await tester.enterText(
        find.byKey(const Key('signup-phone')), '01001234567');
    await tester.enterText(
        find.byKey(const Key('signup-email')), 'new.member@gymreach.test');
    await tester.enterText(
        find.byKey(const Key('signup-password')), 'gymreach2026');
    // The city and the area are no longer typed here: the screen asks for the
    // location, and the address comes from it. What this holds is that the name
    // and the phone he typed are the ones kept.
    await tester.pump();

    await tester.tap(find.byKey(const Key('signup-submit')));
    for (int i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    final Member me = await api.currentMember();
    expect(me.name, 'محمد سامح',
        reason: 'the name he typed, not the part of the email before the @');
    expect(me.phone, '01001234567',
        reason: 'edit profile reads this back instead of asking again');
    expect(me.phone, '01001234567');
  });
}

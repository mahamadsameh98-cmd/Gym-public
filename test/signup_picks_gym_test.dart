import 'package:shared_preferences/shared_preferences.dart';
// Signing up does not send anyone to the gym picker.
//
// Signing up is not joining a gym: a member who has not subscribed to anything
// still belongs in the app, and home is where he finds one. The account starts
// with no gym, and home carries the card that opens the picker.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/auth/sign_up_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class DeviceStore implements SessionStore {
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
  testWidgets('signing up lands without a gym and without the picker',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(
      latency: Duration.zero,
      store: DeviceStore(),
    );
    await tester.pumpWidget(
      TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          theme: buildAppTheme(const NavyTokens()),
          home: SignUpScreen(
            auth: auth,
            api: MockApiClient(latency: Duration.zero),
          ),
        ),
      ),
    );
    await tester.pump();

    final List<TextField> fields =
        tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields.length, greaterThanOrEqualTo(4));
    // Four fields: the city and the area are no longer typed here, they come
    // from the location the screen asks for.
    final List<String> values = <String>[
      'محمد',
      '01000000000',
      'new@example.com',
      'gymreach2026',
    ];
    for (int i = 0; i < values.length; i++) {
      await tester.enterText(find.byType(TextField).at(i), values[i]);
    }
    await tester.pump();

    await tester.ensureVisible(find.text('اعمل الحساب').last);
    await tester.tap(find.text('اعمل الحساب').last);
    await tester.pumpAndSettle();

    // No picker was pushed over the form, and the account exists.
    expect(find.text('اختار جيمك'), findsNothing);
    final Session? session = await auth.current();
    expect(session?.email, 'new@example.com');
  });
}

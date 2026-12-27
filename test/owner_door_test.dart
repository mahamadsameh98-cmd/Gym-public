import 'package:shared_preferences/shared_preferences.dart';
// The owner's door: the address decides, wherever the account came from.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/settings/settings_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class MemorySessionStore implements SessionStore {
  Session? saved;
  bool corrupt = false;

  @override
  Future<Session?> read() async => corrupt ? null : saved;

  @override
  Future<void> write(Session session) async => saved = session;

  @override
  Future<void> clear() async => saved = null;

  final Map<String, StoredAccount> accounts = <String, StoredAccount>{};

  @override
  Future<Map<String, StoredAccount>> readAccounts() async => accounts;

  @override
  Future<void> writeAccount(StoredAccount account) async =>
      accounts[account.email.toLowerCase()] = account;

  @override
  Future<void> removeAccount(String email) async =>
      accounts.remove(email.trim().toLowerCase());
}

Widget _settings(MockAuthService auth, MockApiClient api) => AuthScope(
      auth: auth,
      child: TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          theme: buildAppTheme(const NavyTokens()),
          home: SettingsScreen(api: api, onToggleTheme: () {}),
        ),
      ),
    );

const String _code = 'OWNER-CODE-1';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  testWidgets('an owner who signed up sees the door',
      (WidgetTester tester) async {
    final MemorySessionStore store = MemorySessionStore();
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: store, bootstrapCode: _code);
    await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    await auth.claimOwner(_code);

    await tester
        .pumpWidget(_settings(auth, MockApiClient(latency: Duration.zero)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // The door is the first thing in settings, not something to scroll for.
    expect(find.text('لوحة الإدارة'), findsOneWidget);
  });

  testWidgets('fresh owner enters through settings and sees no fixture revenue',
      (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final auth =
        MockAuthService(
            latency: Duration.zero,
            store: MemorySessionStore(),
            bootstrapCode: _code);
    await auth.signUp(
        name: 'محمد',
        email: 'member@example.com',
        password: 'review-only-123',
        city: 'القاهرة',
        area: 'المعادي');
    await auth.claimOwner(_code);
    final api = MockApiClient(latency: Duration.zero);
    // The door's screens ask the owner record through the API, so the API is
    // told which account is active as well as the auth service.
    await api.setActiveAccount('member@example.com', name: 'محمد');
    await tester.pumpWidget(_settings(auth, api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('لوحة الإدارة'));
    await tester.pumpAndSettle();
    // The door opens the admin's front page now: numbers, what is waiting, and
    // one door per section.
    expect(find.text('لوحة المنصة'), findsOneWidget);
    expect(find.textContaining('412,800'), findsNothing);
    expect(find.text('إيراد المنصة'), findsNothing);
    // The payments section still says the invoices are not available rather
    // than showing a fixture figure.
    await tester.dragUntilVisible(
      find.byKey(const Key('admin-open-all')),
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('admin-open-all')));
    await tester.pumpAndSettle();
    expect(find.text('متابعة الدفع'), findsOneWidget);
    // Sections start closed, so the panel behind this one is opened first.
    await tester.tap(find.text('متابعة الدفع'));
    await tester.pumpAndSettle();
    expect(find.textContaining('فواتير المقدمين لسه مش متاحة'), findsOneWidget);
    expect(find.textContaining('412,800'), findsNothing);
  });

  testWidgets('a member does not see the door', (WidgetTester tester) async {
    final MemorySessionStore store = MemorySessionStore();
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: store, bootstrapCode: _code);
    await auth.signUp(
      name: 'سارة',
      email: 'sara@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );

    await tester
        .pumpWidget(_settings(auth, MockApiClient(latency: Duration.zero)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('لوحة الإدارة'), findsNothing);
  });
}

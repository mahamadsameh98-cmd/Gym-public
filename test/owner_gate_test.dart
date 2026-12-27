import 'package:shared_preferences/shared_preferences.dart';
// What actually opens the admin door, and what the app says when it does not.
//
// He tried his own address and the app answered "wrong email or password",
// which reads as "this app does not know me" rather than "that account does
// not exist on this device yet".

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';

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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  test('an address never opens the door; the build code does, once', () async {
    const String code = 'OWNER-CODE-1';
    final MockAuthService auth = MockAuthService(
        latency: Duration.zero, store: DeviceStore(), bootstrapCode: code);

    // No account yet, so signing in is refused: an address on the allowlist is
    // not a password.
    await expectLater(
      auth.signIn(
        email: 'member@example.com ',
        password: 'gymreach2026',
      ),
      throwsA(isA<AuthFailure>()),
    );

    final Session first = await auth.signUp(
      name: 'محمد',
      email: 'member@example.com ',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    // Signing up with the owner's address is still just an account.
    expect(first.isOwner, isFalse);

    // The code is what makes the device's owner. A second tap with the right
    // code changes nothing, and a wrong code never gets there.
    final Session claimed = await auth.claimOwner(code);
    expect(claimed.isOwner, isTrue);
    expect((await auth.claimOwner(code)).isOwner, isTrue);
    await expectLater(
      MockAuthService(
              latency: Duration.zero,
              store: DeviceStore(),
              bootstrapCode: 'OTHER-CODE')
          .claimOwner('OTHER-CODE'),
      throwsA(isA<AuthFailure>()),
    );

    await auth.signOut();
    final Session back = await auth.signIn(
      email: 'member@example.com'.toUpperCase(),
      password: 'gymreach2026',
    );
    expect(back.isOwner, isTrue);
  });

  test('a build with no code cannot make an owner at all', () async {
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: DeviceStore());
    await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    await expectLater(
      auth.claimOwner('anything'),
      throwsA(isA<AuthFailure>()),
    );
    expect((await auth.current())!.isOwner, isFalse);
  });

  test('an address off the allowlist still cannot invent an account', () async {
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: DeviceStore());
    await expectLater(
      auth.signIn(email: 'someone@example.com', password: 'gymreach2026'),
      throwsA(isA<AuthFailure>()),
    );
  });

  test('the demo account the sign-in screen prints is not an owner', () async {
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: DeviceStore());
    final Session s = await auth.signIn(
      email: MockAuthService.demoEmail,
      password: MockAuthService.demoPassword,
    );
    expect(s.isOwner, isFalse,
        reason: 'a printed demo credential must never grant the admin door');
  });

  test('a stranger is not an owner', () async {
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: DeviceStore());
    final Session s = await auth.signUp(
      name: 'سارة',
      email: 'sara@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect(s.isOwner, isFalse);
  });
}

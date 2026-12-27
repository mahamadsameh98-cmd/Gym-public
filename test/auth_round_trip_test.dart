import 'package:shared_preferences/shared_preferences.dart';
// Sign up, kill the session, sign back in.
//
// The bug this guards, reported from a real install: a member registered, the
// app was closed, and signing in afterwards said the email or password was
// wrong - because the account lived only in the memory of the process that
// created it, and only the session was written to the device.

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
  test('an account made in one launch signs in in the next', () async {
    final DeviceStore device = DeviceStore();
    final MockAuthService first =
        MockAuthService(latency: Duration.zero, store: device);
    final Session created = await first.signUp(
      name: 'محمد سامح',
      email: 'new.member@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );

    // The process dies: nothing survives except what reached the device.
    final MockAuthService next =
        MockAuthService(latency: Duration.zero, store: device);
    final Session signedIn = await next.signIn(
      email: 'new.member@example.com',
      password: 'gymreach2026',
    );

    expect(signedIn.memberId, created.memberId);
    expect(signedIn.email, 'new.member@example.com');
    expect(signedIn.name, 'محمد سامح');
    expect(signedIn.isOwner, created.isOwner);
  });

  test('a wrong password still fails after the account is stored', () async {
    final DeviceStore device = DeviceStore();
    final MockAuthService first =
        MockAuthService(latency: Duration.zero, store: device);
    await first.signUp(
      name: 'سارة',
      email: 'sara@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    final MockAuthService next =
        MockAuthService(latency: Duration.zero, store: device);
    expect(
      () => next.signIn(email: 'sara@example.com', password: 'short'),
      throwsA(isA<AuthFailure>()),
    );
  });

  test('the session gate and the owner check both see the same session',
      () async {
    final DeviceStore device = DeviceStore();
    // Ownership is claimed once with the build's code. The demo credential is
    // not an owner by itself, which is the hole this pair of tests guards.
    const String code = 'OWNER-CODE-1';
    final MockAuthService first = MockAuthService(
        latency: Duration.zero, store: device, bootstrapCode: code);
    await first.signIn(
      email: MockAuthService.demoEmail,
      password: MockAuthService.demoPassword,
    );
    final Session beforeClaim = (await first.current())!;
    expect(beforeClaim.isOwner, isFalse,
        reason: 'signing in as the demo account must not make anyone an owner');
    await first.claimOwner(code);

    // A cold start asks twice in the same frame: once for the gate, once for
    // the owner's premium. Both must get the session, not one of them "not yet".
    final MockAuthService next = MockAuthService(
        latency: Duration.zero, store: device, bootstrapCode: code);
    final List<Session?> answers = await Future.wait(<Future<Session?>>[
      next.current(),
      next.current(),
    ]);
    expect(answers.first, isNotNull);
    expect(answers.last, isNotNull);
    expect(answers.first!.email, MockAuthService.demoEmail);
    expect(answers.last!.isOwner, isTrue);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sign up, sign out, sign in again with different case and spaces',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      name: 'محمد',
      email: '  member@example.com ',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    await auth.signOut();
    final session = await auth.signIn(
      email: 'member@example.com',
      password: 'password123',
    );
    // Signing up and back in gets the same account, and never the owner role:
    // the role is claimed once, with the build's code, not by an address.
    expect(session.isOwner, isFalse);
  });

  test('the stranded install gets back in, and is not the owner for it',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    // Exactly what a build before 2.0.7 left behind: a session on disk and no
    // account record, which is the lockout he hit.
    await PrefsSessionStore().write(
      const Session(
        memberId: 'm-1',
        email: 'member@example.com',
        name: 'محمد',
      ),
    );
    await auth.current();
    await auth.signOut();
    // The way back in is signing up again, and that gets him an account, not
    // the admin door: an address is not a role.
    final Session session = await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect(session.isOwner, isFalse);
    expect(await auth.owner(), isNull);
  });

  test('an owner address does not mint itself from an arbitrary password',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    // Signing in with an owner address and a password nobody set is refused:
    // the address is not a credential on its own.
    await expectLater(
      auth.signIn(
        email: 'member@Example.com',
        password: 'password123',
      ),
      throwsA(isA<AuthFailure>()),
    );
    // Signing up with it makes an ordinary account. This is the hole the audit
    // found: the flag used to come from the typed address, so anyone who typed
    // it with any password was the platform owner.
    final Session made = await auth.signUp(
      name: 'محمد',
      email: 'member@Example.com',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect(made.isOwner, isFalse);
    expect(await auth.owner(), isNull,
        reason: 'no record, no owner, whatever the address says');
  });

  test('the owner role is claimed once, with the build code, and survives',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(
        latency: Duration.zero, bootstrapCode: 'CODE-1234');
    final Session made = await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect(made.isOwner, isFalse);

    await expectLater(auth.claimOwner('wrong'), throwsA(isA<AuthFailure>()));
    expect((await auth.current())!.isOwner, isFalse);

    final Session claimed = await auth.claimOwner('CODE-1234');
    expect(claimed.isOwner, isTrue);
    expect((await auth.owner())?.email, 'member@example.com');

    // The record is on the device, so the next sign-in is still the owner.
    await auth.signOut();
    final Session again = await auth.signIn(
      email: 'member@example.com',
      password: 'password123',
    );
    expect(again.isOwner, isTrue);

    // Another address on the same device is not the owner.
    final Session other = await auth.signUp(
      name: 'حد تاني',
      email: 'someone@example.test',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect(other.isOwner, isFalse);
  });

  test('a build with no owner code cannot make anyone the owner', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    await expectLater(auth.claimOwner(''), throwsA(isA<AuthFailure>()));
    await expectLater(auth.claimOwner('anything'), throwsA(isA<AuthFailure>()));
    expect(await auth.owner(), isNull);
  });

  test('the published demo account is not an owner', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    final Session demo = await auth.signIn(
      email: MockAuthService.demoEmail,
      password: MockAuthService.demoPassword,
    );
    expect(demo.isOwner, isFalse,
        reason: 'one constant in the APK must not open the admin door');
    expect(await auth.owner(), isNull);
  });

  test('a non-owner address that never signed up is told so', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await expectLater(
      auth.signIn(email: 'someone@example.com', password: 'password123'),
      throwsA(
        isA<AuthFailure>().having(
          (AuthFailure e) => e.message,
          'message',
          contains('مش متسجل'),
        ),
      ),
    );
  });

  test('reset gives a review code and sets a new password', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    await auth.signOut();
    final ticket =
        await auth.requestPasswordReset(' member@example.com ');
    expect(ticket.reviewCode, isNotNull);
    expect(ticket.accountExists, isTrue);
    await expectLater(
      auth.confirmPasswordReset(
        email: 'member@example.com',
        code: '000000',
        newPassword: 'newpassword1',
      ),
      throwsA(isA<AuthFailure>()),
    );
    await auth.confirmPasswordReset(
      email: 'member@example.com',
      code: ticket.reviewCode!,
      newPassword: 'newpassword1',
    );
    final session = await auth.signIn(
      email: 'member@example.com',
      password: 'newpassword1',
    );
    expect(session.email, 'member@example.com');
    expect(session.isOwner, isFalse,
        reason: 'a reset changes the password and nothing else');
  });

  test('reset on an address with no account creates it, as an ordinary one',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    final ticket = await auth.requestPasswordReset('member@example.com');
    expect(ticket.accountExists, isFalse);
    await auth.confirmPasswordReset(
      email: 'member@example.com',
      code: ticket.reviewCode!,
      newPassword: 'password123',
    );
    final session = await auth.signIn(
      email: 'member@example.com',
      password: 'password123',
    );
    expect(session.email, 'member@example.com');
    expect(session.isOwner, isFalse);
  });
}

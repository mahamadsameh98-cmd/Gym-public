// A member whose account exists on the server signs in even when this device
// has never seen the address. A wrong password is still a wrong password.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/resilient_auth_service.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The server, as far as this test cares: one address with one password.
class _FakeServer implements AuthService {
  _FakeServer({required this.email, required this.password});

  final String email;
  final String password;
  int signInCalls = 0;

  @override
  Stream<Session?> get changes => const Stream<Session?>.empty();

  @override
  Future<Session?> current() async => null;

  @override
  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (email != this.email || password != this.password) {
      throw const AuthFailure('الإيميل أو الباسورد مش مظبوطين',
          kind: AuthFailureKind.wrongCredentials);
    }
    return Session(memberId: 'uid-1', email: email, name: 'محمد');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a wiped device does not lock out an account the server knows',
      () async {
    final MockAuthService local = MockAuthService(
      latency: Duration.zero,
      owner: OwnerRecord(),
    );
    final _FakeServer server = _FakeServer(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
    );
    final ResilientAuthService auth = ResilientAuthService(
      local: local,
      server: () async => server,
    );

    // The device has no record of this address: the local answer alone is the
    // line that locked him out tonight.
    await expectLater(
      local.signIn(email: 'member@example.com', password: 'Correct-Horse-9'),
      throwsA(isA<AuthFailure>()),
    );

    final Session session = await auth.signIn(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
    );
    expect(session.email, 'member@example.com');
    expect(server.signInCalls, 1);
  });

  test('a wrong password does not fall through to the server', () async {
    final MockAuthService local = MockAuthService(
      latency: Duration.zero,
      owner: OwnerRecord(),
    );
    // The address exists on this device, so the local answer is the answer.
    await local.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'right-password',
      city: 'القاهرة',
      area: 'المعادي',
    );
    final _FakeServer server = _FakeServer(
      email: 'member@example.com',
      password: 'server-password',
    );
    final ResilientAuthService auth = ResilientAuthService(
      local: local,
      server: () async => server,
    );

    await expectLater(
      auth.signIn(email: 'member@example.com', password: 'wrong-password'),
      throwsA(isA<AuthFailure>()),
    );
    expect(server.signInCalls, 0);
  });
}

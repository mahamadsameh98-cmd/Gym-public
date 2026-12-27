// A signed-in member stays signed in.
//
// The bug this guards: the session lived only in memory, so the phone killing
// the app sent the member back to the sign-in screen on every cold start.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemorySessionStore implements SessionStore {
  MemorySessionStore({this.saved, this.unreadable = false});

  Session? saved;
  bool unreadable;

  @override
  Future<Session?> read() async => unreadable ? null : saved;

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  test('signing in writes the session, a cold start reads it back', () async {
    final MemorySessionStore store = MemorySessionStore();
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: store);
    await auth.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect(store.saved?.email, 'member@example.com');

    final MockAuthService cold =
        MockAuthService(latency: Duration.zero, store: store);
    final Session? restored = await cold.current();
    expect(restored?.email, 'member@example.com');
    expect(restored?.name, 'محمد');
    // Signing up with that address is signing up as a member: the role is a
    // record claimed with the build's code, never the address.
    expect(restored?.isOwner, isFalse);
  });

  test('signing out clears the store', () async {
    final MemorySessionStore store = MemorySessionStore();
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: store);
    await auth.signIn(
        email: MockAuthService.demoEmail,
        password: MockAuthService.demoPassword);
    await auth.signOut();
    expect(store.saved, isNull);

    final MockAuthService cold =
        MockAuthService(latency: Duration.zero, store: store);
    expect(await cold.current(), isNull);
  });

  test('an unreadable store falls back to no session', () async {
    final MockAuthService auth = MockAuthService(
      latency: Duration.zero,
      store: MemorySessionStore(unreadable: true),
    );
    expect(await auth.current(), isNull);
  });

  test('an address that is not on the list is a member', () async {
    final MemorySessionStore store = MemorySessionStore();
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: store);
    final Session first = await auth.signUp(
      name: 'الأول',
      email: 'first@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    // The address is not a role any more: signing up with an owner's address
    // is signing up as a member.
    expect(first.isOwner, isFalse);
  });

  test('a member who signed in comes back to the app, not to sign-in',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MemorySessionStore store = MemorySessionStore();
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: store);
    await auth.signUp(
      name: 'سارة',
      email: 'sara@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );

    final MockAuthService cold =
        MockAuthService(latency: Duration.zero, store: store);
    expect(await cold.current(), isNotNull);
  });
}

// The device store holds no password.
//
// The bug this guards: the account row carried the password in clear text in
// shared preferences, next to the rest of the account, and the app shipped with
// allowBackup on, so the file could leave the phone through a backup. The row
// holds a salted, stretched hash now, and a store written the old way is
// rewritten on first read.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/password_hash.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the hash verifies the password and nothing else', () {
    final PasswordHash h = PasswordHash.of('pass12345');
    expect(h.matches('pass12345'), isTrue);
    expect(h.matches('pass12346'), isFalse);
    expect(h.matches(''), isFalse);
    // Two accounts with the same password get different salts and hashes.
    final PasswordHash other = PasswordHash.of('pass12345');
    expect(other.salt, isNot(h.salt));
    expect(other.hash, isNot(h.hash));
    // The password itself is not in the stored form.
    expect(h.salt.contains('pass12345'), isFalse);
    expect(h.hash.contains('pass12345'), isFalse);
  });

  test('signing up writes no password to the store', () async {
    final MockAuthService auth =
        MockAuthService(latency: Duration.zero, store: PrefsSessionStore());
    await auth.signUp(
        name: 'حد جديد',
        email: 'brand.new@gymreach.test',
        password: 'pass12345',
        city: 'القاهرة',
        area: 'المعادي');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString('gymreach.accounts.v1') ?? '';
    expect(raw, isNotEmpty);
    expect(raw.contains('pass12345'), isFalse);
    expect(raw.contains('"password"'), isFalse);
    expect(raw.contains('"hash"'), isTrue);
    // And the password still works.
    final Session s = await auth.signIn(
        email: 'brand.new@gymreach.test', password: 'pass12345');
    expect(s.email, 'brand.new@gymreach.test');
  });

  test('a store written the old way is rewritten on first read', () async {
    // Exactly the shape an earlier build left on the device.
    final String legacy = jsonEncode(<Map<String, String>>[
      <String, String>{
        'email': 'old.member@gymreach.test',
        'password': 'oldpass123',
        'name': 'عضو قديم',
        'owner': '0',
      },
    ]);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'gymreach.accounts.v1': legacy,
    });
    final PrefsSessionStore store = PrefsSessionStore();
    final Map<String, StoredAccount> accounts = await store.readAccounts();
    expect(accounts.containsKey('old.member@gymreach.test'), isTrue);
    // The account still works with the password it had.
    expect(accounts['old.member@gymreach.test']!.matches('oldpass123'), isTrue);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String after = prefs.getString('gymreach.accounts.v1') ?? '';
    expect(after.contains('oldpass123'), isFalse);
    expect(after.contains('"password"'), isFalse);
  });

  test('a legacy row that called itself the owner is an ordinary account',
      () async {
    // Builds before 2.0.49 wrote an owner flag into the account row. Reading it
    // back must not hand the role over, and the rewrite drops the field.
    final String legacy = jsonEncode(<Map<String, String>>[
      <String, String>{
        'email': 'member@example.com',
        'password': 'oldpass123',
        'name': 'محمد',
        'owner': '1',
      },
    ]);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'gymreach.accounts.v1': legacy,
      'gymreach.session.v1': jsonEncode(<String, String>{
        'memberId': 'm-1',
        'email': 'member@example.com',
        'name': 'محمد',
        'demo': '0',
      }),
    });
    final Session? session = await PrefsSessionStore().read();
    expect(session!.isOwner, isFalse);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await PrefsSessionStore().readAccounts();
    final String after = prefs.getString('gymreach.accounts.v1') ?? '';
    expect(after.contains('"owner"'), isFalse);
  });
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/firebase_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The session has to come back on a phone with no network.
///
/// Firestore does not fail when there is no connection, it waits, and the app
/// sat on a blank account screen while it did: the member was standing in the
/// gym with his session in his hand and nothing on the screen. The two reads
/// that add to the session (the name the account was created with, and the
/// server's role) are bounded now, and what they learned last time is kept on
/// the device, so a session that comes up offline still carries both.

class _NeverFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #collection) {
      return _NeverCollection();
    }
    return super.noSuchMethod(invocation);
  }
}

class _NeverCollection implements CollectionReference<Map<String, dynamic>> {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #doc) {
      return _NeverDoc();
    }
    return super.noSuchMethod(invocation);
  }
}

class _NeverDoc implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) =>
      Completer<DocumentSnapshot<Map<String, dynamic>>>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A database that answers, with one document carrying a name and no role.
class _AnsweringFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #collection) {
      return _AnsweringCollection();
    }
    return super.noSuchMethod(invocation);
  }
}

class _AnsweringCollection
    implements CollectionReference<Map<String, dynamic>> {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #doc) {
      return _AnsweringDoc();
    }
    return super.noSuchMethod(invocation);
  }
}

class _AnsweringDoc implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) async =>
      _Snapshot(<String, dynamic>{'name': 'محمد سامح'});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Snapshot implements DocumentSnapshot<Map<String, dynamic>> {
  _Snapshot(this._data);

  final Map<String, dynamic> _data;

  @override
  bool get exists => true;

  @override
  Map<String, dynamic>? data() => _data;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser implements fb.User {
  _FakeUser(this.uid);

  @override
  final String uid;

  @override
  String? get displayName => null;

  @override
  String? get email => 'member@example.com';

  @override
  bool get emailVerified => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth implements fb.FirebaseAuth {
  _FakeAuth(this.user);

  final fb.User user;

  @override
  fb.User? get currentUser => user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a database that never answers still returns the session', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'auth.name.v1:uid-offline': 'محمد',
    });
    final FirebaseAuthService service = FirebaseAuthService(
      auth: _FakeAuth(_FakeUser('uid-offline')),
      firestore: _NeverFirestore(),
      readBudget: const Duration(milliseconds: 150),
    );

    final Stopwatch watch = Stopwatch()..start();
    final Session? session = await service.current();
    watch.stop();

    expect(session, isNotNull);
    expect(session!.memberId, 'uid-offline');
    expect(session.isSuperAdmin, isFalse);
    // The name it learned on an earlier run, not the address.
    expect(session.name, 'محمد');
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)),
        reason: 'the session must not wait for a database that is not there');
  });

  test('the name the server gave is kept for the next run', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final FirebaseAuthService online = FirebaseAuthService(
      auth: _FakeAuth(_FakeUser('uid-cache')),
      firestore: _AnsweringFirestore(),
      readBudget: const Duration(milliseconds: 500),
    );
    final Session? first = await online.current();
    expect(first!.name, 'محمد سامح');

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('auth.name.v1:uid-cache'), 'محمد سامح');

    // The next launch has no network at all.
    final FirebaseAuthService offline = FirebaseAuthService(
      auth: _FakeAuth(_FakeUser('uid-cache')),
      firestore: _NeverFirestore(),
      readBudget: const Duration(milliseconds: 150),
    );
    final Session? second = await offline.current();
    expect(second!.name, 'محمد سامح');
  });

  test('a failed role read never makes an ordinary member an admin', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final FirebaseAuthService service = FirebaseAuthService(
      auth: _FakeAuth(_FakeUser('uid-role')),
      firestore: _NeverFirestore(),
      readBudget: const Duration(milliseconds: 150),
    );
    final Session? session = await service.current();
    expect(session!.isSuperAdmin, isFalse);
  });
}

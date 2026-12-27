// Accounts on the real project: the errors a screen sees are the same facts as
// the local service's, and the member document is one record per account.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/firebase_auth_service.dart';
import 'package:gym_reach/data/demo_flags.dart';
import 'package:gym_reach/data/firebase/firebase_options.dart';
import 'package:gym_reach/data/firebase/member_document.dart';

void main() {
  test('the build talks to the project the owner registered', () {
    // The values the google-services.json for com.gymreach.gym_reach carries.
    expect(FirebaseOptionsFor.projectId, 'gymreach-app-eg');
    expect(FirebaseOptionsFor.projectNumber, '522898521555');
    expect(FirebaseOptionsFor.androidAppId,
        '1:522898521555:android:16dac384c03e6f3eac8326');
    expect(FirebaseOptionsFor.storageBucket,
        'gymreach-app-eg.firebasestorage.app');
  });

  // The default changed on purpose: with accounts kept on the device, an
  // install that wiped the app's data locked a member out of an account that
  // still existed on the server. The guard for the new default lives in
  // signin_is_server_by_default_test.dart.
  test('Firebase accounts are on unless a build asks for the device store', () {
    expect(firebaseAccounts, isTrue);
  });

  test('a missing account is a way forward, a wrong password is not', () {
    final AuthFailure none = authFailureFor('user-not-found', null);
    expect(none.kind, AuthFailureKind.noAccountOnDevice);

    final AuthFailure wrong = authFailureFor('wrong-password', null);
    expect(wrong.kind, AuthFailureKind.wrongCredentials);

    final AuthFailure taken = authFailureFor('email-already-in-use', null);
    expect(taken.kind, AuthFailureKind.emailInUse);

    // A failure with no way forward promises none.
    final AuthFailure other = authFailureFor('something-new', 'boom');
    expect(other.kind, AuthFailureKind.other);
    expect(other.message, 'boom');
  });

  test('a network failure says so instead of blaming the password', () {
    final AuthFailure offline = authFailureFor('network-request-failed', null);
    expect(offline.kind, AuthFailureKind.other);
    expect(offline.message.contains('نت'), isTrue);
  });

  test('both spellings of a Firebase code are the same fact', () {
    expect(authFailureFor('email-already-in-use', null).kind,
        AuthFailureKind.emailInUse);
    expect(authFailureFor('ERROR_EMAIL_ALREADY_IN_USE', null).kind,
        AuthFailureKind.emailInUse);
    expect(authFailureFor('weak-password', null).message.contains('قصير'), isTrue);
    expect(authFailureFor('ERROR_WEAK_PASSWORD', null).message.contains('قصير'),
        isTrue);
  });

  test('a project with Email/Password off says so, not "try again"', () {
    final AuthFailure off = authFailureFor('operation-not-allowed', null);
    expect(off.message.contains('مش مفعّل'), isTrue);
    expect(off.message.contains('جرّب تاني'), isFalse,
        reason: 'retrying cannot fix a provider that is switched off');
  });

  test('the member document is one record per account, and it round-trips', () {
    final MemberDocument doc = MemberDocument(
      uid: 'uid-1',
      email: 'a@b.test',
      name: 'محمد',
      city: 'القاهرة',
      area: 'المعادي',
      createdAt: DateTime.utc(2026, 12, 14, 9, 30),
    );
    final Map<String, dynamic> map = doc.toMap();
    expect(map.keys.toSet(),
        <String>{'email', 'name', 'city', 'area', 'createdAt'});

    final MemberDocument? back = MemberDocument.fromMap('uid-1', map);
    expect(back, isNotNull);
    expect(back!.email, 'a@b.test');
    expect(back.name, 'محمد');
    expect(back.createdAt, DateTime.utc(2026, 12, 14, 9, 30));

    expect(MemberDocument.fromMap('uid-2', <String, dynamic>{'name': 'x'}),
        isNull,
        reason: 'a document with no email is not a member record');
  });
}

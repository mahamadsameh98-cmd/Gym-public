// The build signs in against the server unless someone says otherwise.
//
// This is a guard, not a preference: the build that trusted only the device
// record locked a paying member out of his own account after an install wiped
// the app's data. A flag that has to be remembered is how that happened, so the
// default is asserted here.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/demo_flags.dart';

void main() {
  test('accounts come from the server in an ordinary build', () {
    expect(firebaseAccounts, isTrue,
        reason: 'a build that only trusts the device record can lock a member out');
  });

  test('the CI build does not turn it off', () {
    final String yml =
        File('.github/workflows/build.yml').readAsStringSync();
    expect(yml.contains("FIREBASE_ACCOUNTS=\${{ github.event.inputs.firebase_accounts || 'false' }}"),
        isFalse,
        reason: 'the workflow would override the default with false');
    expect(yml.contains("|| 'true'"), isTrue);
  });
}

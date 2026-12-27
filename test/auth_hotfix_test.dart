// The three ways a sign-in or a sign-up can end, and the two things a
// half-made account must never look like.
//
// The bug this guards: a sign-up that made the account and then failed in the
// step after it read as "the account failed". The member signed up again, and
// his own new address answered that it was taken, and the form then sent him to
// sign in with a screen that could not tell him anything useful.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/firebase_auth_service.dart';
import 'package:gym_reach/features/auth/sign_up_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An account service that answers with whatever the test says, and counts how
/// often it was asked.
class _ScriptedAuth implements AuthService {
  @override
  Future<void> applyReferralCode(String code) async {}

  _ScriptedAuth({this.pendingRecord = false, this.failWith});

  final bool pendingRecord;
  final AuthFailure? failWith;
  int signUps = 0;
  int signIns = 0;

  /// Held open so a second tap can land while the first call is still running,
  /// which is the case the guard exists for.
  Completer<void>? gate;

  @override
  bool get lastSignUpLeftRecordPending => pendingRecord;

  @override
  Stream<Session?> get changes => const Stream<Session?>.empty();

  @override
  Future<Session?> current() async => null;

  @override
  Future<Session?> owner() async => null;

  @override
  Future<Session> signUp({
    required String name,
    String phone = '',
    String referralCode = '',
    required String email,
    required String password,
    required String city,
    required String area,
  }) async {
    signUps++;
    if (gate != null) {
      await gate!.future;
    }
    if (failWith != null) {
      throw failWith!;
    }
    return Session(memberId: 'uid', email: email, name: name);
  }

  @override
  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    signIns++;
    if (failWith != null) {
      throw failWith!;
    }
    return Session(memberId: 'uid', email: email, name: 'اسم');
  }

  @override
  Future<Session> signInWithGoogle() async =>
      throw const AuthFailure('لا');

  @override
  Future<Session> changeEmail(String newEmail, {String? name}) async =>
      Session(memberId: 'uid', email: newEmail, name: name ?? '');

  @override
  Future<PasswordResetTicket> requestPasswordReset(String email) async =>
      const PasswordResetTicket();

  @override
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {}

  @override
  Future<Session> claimOwner(String code) async =>
      throw const AuthFailure('لا');

  @override
  Future<void> signOut() async {}
}

final GlobalKey<NavigatorState> _nav = GlobalKey<NavigatorState>();

/// The form is pushed over an empty first screen, the way the app opens it.
/// Pushed, not home: a form that pops itself is exactly what the app does, and
/// popping the only route would take the messenger away with it.
Future<void> _open(WidgetTester tester, Widget form) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      navigatorKey: _nav,
      theme: buildAppTheme(const NavyTokens()),
      home: const Scaffold(body: SizedBox.shrink()),
    ),
  ));
  _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => form));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

Future<void> _fillForm(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('signup-name')), 'محمد');
  await tester.enterText(
      find.byKey(const Key('signup-email')), 'someone@gymreach.test');
  await tester.enterText(
      find.byKey(const Key('signup-password')), 'password123');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the three failures are told apart, in both spellings', () {
    // No account at all: the way forward is to make one.
    expect(authFailureFor('user-not-found', null).kind,
        AuthFailureKind.noAccountOnDevice);
    expect(authFailureFor('ERROR_USER_NOT_FOUND', null).kind,
        AuthFailureKind.noAccountOnDevice);
    // The address has an account: the way forward is to sign in.
    expect(authFailureFor('email-already-in-use', null).kind,
        AuthFailureKind.emailInUse);
    expect(authFailureFor('ERROR_EMAIL_ALREADY_IN_USE', null).kind,
        AuthFailureKind.emailInUse);
    // A wrong password is neither of those.
    expect(authFailureFor('wrong-password', null).kind,
        AuthFailureKind.wrongCredentials);
    expect(authFailureFor('invalid-credential', null).kind,
        AuthFailureKind.wrongCredentials);
  });

  testWidgets('two taps on the sign-up button make one account',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _ScriptedAuth auth = _ScriptedAuth()..gate = Completer<void>();
    await _open(tester, SignUpScreen(auth: auth));
    await _fillForm(tester);

    await tester.tap(find.byKey(const Key('signup-submit')));
    await tester.pump();
    // The second tap lands while the first call is still in flight.
    await tester.tap(find.byKey(const Key('signup-submit')), warnIfMissed: false);
    await tester.pump();
    auth.gate!.complete();
    await _settle(tester);

    expect(auth.signUps, 1);
  });

  testWidgets('a record still on its way is said out loud, not hidden',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _open(tester, SignUpScreen(auth: _ScriptedAuth(pendingRecord: true)));
    await _fillForm(tester);
    await tester.tap(find.byKey(const Key('signup-submit')));
    await _settle(tester);

    expect(find.byType(SnackBar), findsOneWidget,
        reason: 'exceptions: ${tester.takeException()}');
    expect(find.textContaining('ملفك لسه ما اتحفظش'), findsOneWidget);
  });

  testWidgets('a failed sign-up says what to do next',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const AuthFailure taken = AuthFailure(
        'الإيميل ده عليه حساب بالفعل. سجّل الدخول بيه بدل ما تعمل واحد جديد.',
        kind: AuthFailureKind.emailInUse);
    final SignUpScreen screen =
        SignUpScreen(auth: _ScriptedAuth(failWith: taken));
    await _open(tester, screen);
    await _fillForm(tester);
    await tester.tap(find.byKey(const Key('signup-submit')));
    await _settle(tester);

    // The message, and the door out of it.
    expect(find.textContaining('عليه حساب بالفعل'), findsOneWidget);
    expect(find.byKey(const Key('signup-go-sign-in')), findsOneWidget);
  });
}

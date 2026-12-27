// The sign-in dead end: an address with no account on this device used to say
// only what was wrong. Now it says what to do, and the way forward is one tap.
// It also must not accuse anyone before they have submitted.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/features/auth/sign_up_screen.dart';
import 'package:gym_reach/widgets/app_field.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

Future<void> _openSignIn(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 932);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(GymReachApp(auth: MockAuthService(latency: Duration.zero)));
  await _settle(tester);
  await tester.tap(find.text('تسجيل الدخول'));
  await _settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('nothing is said while he is still typing', (tester) async {
    await _openSignIn(tester);
    await tester.enterText(find.widgetWithText(AppTextField, 'الإيميل'),
        'member@example.com');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الباسورد'), 'something123');
    await _settle(tester);

    expect(find.byKey(const Key('signin-error')), findsNothing,
        reason: 'no accusation before he submits');
    expect(find.textContaining('مش متسجل'), findsNothing);
    await closeApp(tester);
  });

  testWidgets('an address with no account here says what to do about it',
      (tester) async {
    await _openSignIn(tester);
    await tester.enterText(find.widgetWithText(AppTextField, 'الإيميل'),
        'member@example.com');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الباسورد'), 'something123');
    await tester.tap(find.text('دخول').last);
    await _settle(tester);

    expect(find.byKey(const Key('signin-error')), findsOneWidget);
    expect(find.textContaining('مش متسجل على الجهاز'), findsOneWidget);
    expect(find.byKey(const Key('signin-create-account')), findsOneWidget,
        reason: 'the failure carries its way forward');

    await tester.tap(find.byKey(const Key('signin-create-account')));
    await _settle(tester);

    expect(find.byType(SignUpScreen), findsOneWidget);
    final TextField email = tester.widget<TextField>(find
        .descendant(
            of: find.byType(SignUpScreen), matching: find.byType(TextField))
        .at(2));
    expect(email.controller!.text, 'member@example.com',
        reason: 'the address he typed comes with him');
    await closeApp(tester);
  });

  testWidgets('a wrong password still says only that, with no detour',
      (tester) async {
    // An account exists for the demo member, so the failure is the password.
    await _openSignIn(tester);
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الإيميل'), 'mohamed@gymreach.app');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الباسورد'), 'wrong-one-123');
    await tester.tap(find.text('دخول').last);
    await _settle(tester);

    expect(find.textContaining('مش مظبوطين'), findsOneWidget);
    expect(find.byKey(const Key('signin-create-account')), findsNothing);
    await closeApp(tester);
  });

  test('the two failures are different facts', () {
    const AuthFailure none =
        AuthFailure('x', kind: AuthFailureKind.noAccountOnDevice);
    const AuthFailure wrong =
        AuthFailure('y', kind: AuthFailureKind.wrongCredentials);
    expect(none.kind, isNot(wrong.kind));
    expect(const AuthFailure('z').kind, AuthFailureKind.other,
        reason: 'an unlabelled failure promises no way forward');
  });
}

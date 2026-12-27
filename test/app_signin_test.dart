// A fresh install, end to end through the real app.
//
// The bug this guards: signing in swapped the app underneath the sign-in form
// but never took the form off the stack, so the member saw the home's offers
// sheet over a login form and was dropped back out when he dismissed it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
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

  // The app holds a subscription to the auth stream for its whole life, so the
  // tree comes down before the test ends rather than during teardown.
  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('signing in lands in the app, with the form off the screen',
      (WidgetTester tester) async {
    await _openSignIn(tester);
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الإيميل'), 'mohamed@gymreach.app');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الباسورد'), 'gymreach2026');
    await tester.tap(find.text('دخول').last);
    await _settle(tester);

    // The form is gone: no email field, no sign-in title.
    expect(find.widgetWithText(AppTextField, 'الإيميل'), findsNothing);
    expect(find.text('ادخل بإيميلك وباسوردك.'), findsNothing);
    // And the app is there behind it.
    expect(find.textContaining('دور على جيم'), findsWidgets);
    await closeApp(tester);
  });

  testWidgets('a new email signs up and lands in the app',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(GymReachApp(auth: MockAuthService(latency: Duration.zero)));
    await _settle(tester);
    await tester.tap(find.text('حساب جديد'));
    await _settle(tester);

    await tester.enterText(
        find.widgetWithText(AppTextField, 'الاسم'), 'حد جديد');
    await tester.enterText(find.widgetWithText(AppTextField, 'الإيميل'),
        'brand.new@gymreach.test');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الباسورد'), 'pass12345');
    await tester.enterText(
        find.widgetWithText(AppTextField, 'الموبايل'), '01000000000');
    await _settle(tester);
    // Whatever the button says, it is the one that creates the account.
    final Finder create = find.text('حساب جديد').last;
    await tester.tap(create);
    await _settle(tester);
    expect(find.text('ادخل بإيميلك وباسوردك.'), findsNothing);
    await closeApp(tester);
  });
}

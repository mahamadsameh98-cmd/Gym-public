import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/location/city_lookup.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/onboarding_store.dart';
import 'package:gym_reach/features/onboarding/onboarding_flow.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoLocation implements DeviceLocation {
  @override
  Future<({double lat, double lng})?> currentFix() async => null;

  @override
  LocationProblem? get lastProblem => null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> pump(WidgetTester tester, OnboardingStore store) async {
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: OnboardingBirthdateScreen(
          store: store,
          auth: MockAuthService(),
          location: _NoLocation(),
          lookup: const CityLookup(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('the birthday step has a skip, and a skip stores nothing',
      (WidgetTester tester) async {
    final OnboardingStore store = OnboardingStore();
    await pump(tester, store);
    expect(find.byKey(const Key('onboarding-skip')), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(await store.birthdate(), '');
    // And it still moves on to the next question.
    expect(find.text('انت فين؟'), findsOneWidget);
  });

  testWidgets('a chosen date is stored as a date and shows the age',
      (WidgetTester tester) async {
    final OnboardingStore store = OnboardingStore();
    await pump(tester, store);

    Future<void> pick(Key key, String label) async {
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    // The year list opens at the youngest allowed, so this one is on screen.
    // The date has to have already passed this year: the youngest year is
    // exactly thirteen years back, so a birthday later in the year is still
    // twelve today, and the screen is right to say nothing until it is not.
    // The first of January is always behind us, so the age is exactly 13.
    final int youngest = DateTime.now().year - 13;
    await pick(const Key('birth-day'), '1');
    await pick(const Key('birth-month'), 'يناير');
    await pick(const Key('birth-year'), '$youngest');

    expect(find.byKey(const Key('birth-age')), findsOneWidget);
    await tester.tap(find.byKey(const Key('birthdate-save')));
    await tester.pumpAndSettle();
    expect(await store.birthdate(), '$youngest-01-01');
    expect(find.text('انت فين؟'), findsOneWidget);
  });
}

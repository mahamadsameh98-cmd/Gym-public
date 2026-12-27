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
        home: OnboardingUsernameScreen(
          store: store,
          auth: MockAuthService(),
          location: _NoLocation(),
          lookup: const CityLookup(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a name that is too short is refused, with the reason',
      (WidgetTester tester) async {
    final OnboardingStore store = OnboardingStore();
    await pump(tester, store);
    await tester.enterText(find.byKey(const Key('username-field')), 'mo');
    await tester.pump();
    await tester.tap(find.byKey(const Key('username-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('username-error')), findsOneWidget);
    // Nothing was stored, and the flow did not move on.
    expect(await store.username(), '');
    expect(find.byKey(const Key('username-field')), findsOneWidget);
  });

  testWidgets('a space is refused, and a good name is kept',
      (WidgetTester tester) async {
    final OnboardingStore store = OnboardingStore();
    await pump(tester, store);
    await tester.enterText(
        find.byKey(const Key('username-field')), 'mohamed sameh');
    await tester.pump();
    await tester.tap(find.byKey(const Key('username-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('username-error')), findsOneWidget);

    await tester.enterText(
        find.byKey(const Key('username-field')), 'mohamed_sameh');
    await tester.pump();
    await tester.tap(find.byKey(const Key('username-save')));
    await tester.pumpAndSettle();
    expect(await store.username(), 'mohamed_sameh');
    // And the next question is the birthday.
    expect(find.text('ميلادك امتى؟'), findsOneWidget);
  });
}

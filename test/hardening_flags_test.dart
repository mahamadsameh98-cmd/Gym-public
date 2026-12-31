// The three switches that keep a pilot build from lying: the demo catalogue
// rows, the raw read behind the version line, and the banner that says the
// screens are still on the in-memory client while a real project is up.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/catalogue/member_catalogue.dart';
import 'package:gym_reach/data/demo_flags.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/account/account_screen.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/mock_runtime_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

Gym _realGym(String id) => Gym(
      id: id,
      name: 'جيم من الداتابيز',
      specialties: 'حديد',
      rating: 4.5,
      reviews: 10,
      distanceKm: 1.2,
      dayPrice: 60,
      monthPrice: 600,
      origin: GymOrigin.real,
    );

Widget _accountApp(ApiClient api, AuthService auth) => AuthScope(
      auth: auth,
      child: PaymentScope(
        payments: MockPaymentService(latency: Duration.zero),
        child: SyncScope(
          engine: MockSyncEngine(latency: Duration.zero),
          child: TokensScope(
            tokens: const NavyTokens(),
            child: PhotoScope(
              photo: ProfilePhoto(api),
              child: MaterialApp(
                theme: buildAppTheme(const NavyTokens()),
                home: AccountScreen(api: api, onToggleTheme: () {}),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('the demo catalogue rows follow the build', () {
    test('a build on real data lists the database only', () async {
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      final MemberCatalogue catalogue = MemberCatalogue(
        api: api,
        includeDemo: false,
        realGyms: () async => <Gym>[_realGym('g-real-1')],
      );
      final List<Gym> rows = await catalogue.gyms();
      expect(rows, hasLength(1));
      expect(rows.single.id, 'g-real-1');
      expect(rows.any((Gym g) => g.origin == GymOrigin.demo), isFalse);
    });

    test('the demo build still merges both', () async {
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      final MemberCatalogue catalogue = MemberCatalogue(
        api: api,
        includeDemo: true,
        realGyms: () async => <Gym>[_realGym('g-real-1')],
      );
      final List<Gym> rows = await catalogue.gyms();
      expect(rows.any((Gym g) => g.id == 'g-real-1'), isTrue);
      expect(rows.length, greaterThan(1));
    });

    test('no database and no demo rows is an empty list, not an invented one',
        () async {
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      final MemberCatalogue catalogue =
          MemberCatalogue(api: api, includeDemo: false);
      expect(await catalogue.gyms(), isEmpty);
      expect(await catalogue.coaches(), isEmpty);
    });
  });

  group('the raw read is behind the debug flag', () {
    test('the shipping build has the tools off', () {
      expect(debugTools, isFalse);
    });

    testWidgets('a long press on the version line opens nothing',
        (WidgetTester tester) async {
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      final MockAuthService auth = MockAuthService(latency: Duration.zero);
      await auth.signUp(
        email: 'member@example.com',
        password: 'Correct-Horse-9',
        name: 'صاحب الحساب',
        area: 'المعادي',
        city: 'القاهرة',
      );
      tester.view.physicalSize = const Size(430, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(_accountApp(api, auth));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('account-version')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('account-version')), findsOneWidget);
      await tester.longPress(find.byKey(const Key('account-version')));
      await tester.pumpAndSettle();
      expect(
        find.text('آخر قراءة إن بودي — اللي الكاميرا قرأته'),
        findsNothing,
      );
    });
  });

  group('the in-memory banner', () {
    testWidgets('shows when a project is up and the client is the mock',
        (WidgetTester tester) async {
      await tester.pumpWidget(TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          home: Scaffold(
            body: MockRuntimeBanner(firebasePresent: true, onMock: true),
          ),
        ),
      ));
      expect(find.byKey(const Key('mock-runtime-banner')), findsOneWidget);
      expect(apiIsMock(MockApiClient(latency: Duration.zero)), isTrue);
    });

    testWidgets('a screen whose data survives gets no red bar',
        (WidgetTester tester) async {
      await tester.pumpWidget(TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          home: Scaffold(
            body: MockRuntimeBanner(
              firebasePresent: true,
              onMock: true,
              memoryOnly: false,
            ),
          ),
        ),
      ));
      expect(find.byKey(const Key('mock-runtime-banner')), findsNothing,
          reason: 'a red bar over a screen that saves is a bar nobody reads');
    });

    testWidgets('no bar when the client is not the mock one',
        (WidgetTester tester) async {
      await tester.pumpWidget(TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          home: Scaffold(
            body: MockRuntimeBanner(firebasePresent: true, onMock: false),
          ),
        ),
      ));
      expect(find.byKey(const Key('mock-runtime-banner')), findsNothing);
    });

    testWidgets('stays out of the way when there is no project',
        (WidgetTester tester) async {
      await tester.pumpWidget(TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          home: Scaffold(
            body: MockRuntimeBanner(firebasePresent: false, onMock: true),
          ),
        ),
      ));
      expect(find.byKey(const Key('mock-runtime-banner')), findsNothing);
    });
  });

  test('the release workflow refuses to build off the real accounts', () {
    final String workflow =
        File('.github/workflows/build.yml').readAsStringSync();
    expect(workflow, contains('refusing to build a release artifact'));
    expect(workflow, contains('FIREBASE_ACCOUNTS'));
  });
}

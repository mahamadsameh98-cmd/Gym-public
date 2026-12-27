// The search field clears where he is typing, and the sheet's buttons read in
// the right order for Arabic.
//
// Both of these were got wrong once by testing against a screen with the ad
// popup still open: its modal barrier sits over the header, so every tap aimed
// at the header landed on the barrier instead. The popup is closed first here,
// the way a member closes it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _openHome(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final MockApiClient api = MockApiClient(latency: Duration.zero);
  final MockAuthService auth = MockAuthService(latency: Duration.zero);
  await auth.signUp(
    email: 'member@example.com',
    password: 'Correct-Horse-9',
    name: 'عضو',
    area: 'المعادي',
    city: 'القاهرة',
  );

  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(AuthScope(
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
              builder: (BuildContext context, Widget? child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child ?? const SizedBox.shrink(),
              ),
              home: CustomerHomeScreen(
                api: api,
                onOpenGym: (String _) {},
                onOpenCoach: (String _) {},
                onOpenAccount: () {},
              ),
            ),
          ),
        ),
      ),
    ),
  ));
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
  await _closeAdPopup(tester);
}

/// The ad popup is a modal sheet that opens with the screen. Its barrier sits
/// over the header, so a tap on anything in the header hits the barrier until
/// it is closed.
Future<void> _closeAdPopup(WidgetTester tester) async {
  final Finder close = find.byKey(const Key('ad-popup-close'));
  if (close.evaluate().isEmpty) {
    return;
  }
  await tester.tap(close);
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  testWidgets('the clear button appears with text and empties the field',
      (WidgetTester tester) async {
    await _openHome(tester);

    expect(find.byKey(const Key('search-clear')), findsNothing);

    await tester.enterText(find.byType(TextField).first, 'جيم');
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const Key('search-clear')), findsOneWidget);

    await tester.tap(find.byKey(const Key('search-clear')));
    await tester.pump(const Duration(milliseconds: 200));

    final TextField field =
        tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller!.text, isEmpty);
    expect(find.byKey(const Key('search-clear')), findsNothing);
  });

  testWidgets('the sheet reads primary first in Arabic',
      (WidgetTester tester) async {
    await _openHome(tester);

    await tester.tap(find.byKey(const Key('home-filter')));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    final double primary = tester.getCenter(find.text('اعرض النتايج')).dx;
    final double secondary = tester.getCenter(find.text('امسح')).dx;
    // Right to left: the first thing read is on the right, and that has to be
    // the primary action.
    expect(primary, greaterThan(secondary));
  });
}

// Every row on حسابي has to carry something. When a row was gated off, its
// shell stayed behind as a blank block the member could tap but not read.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/account/account_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/surface_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, MockApiClient api, MockAuthService auth) => AuthScope(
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
                home: home,
              ),
            ),
          ),
        ),
      ),
    );

/// Every tappable row, checked for an icon and a label inside it.
void _expectNoEmptyRows(WidgetTester tester) {
  final List<Element> rows = find
      .byWidgetPredicate((Widget w) => w is InkWell)
      .evaluate()
      .toList();
  expect(rows, isNotEmpty);
  for (final Element row in rows) {
    final Finder inside = find.descendant(
      of: find.byElementPredicate((Element e) => e == row),
      matching: find.byWidgetPredicate(
        (Widget w) => w is Text || w is Icon || w is Image,
      ),
    );
    expect(inside, findsWidgets,
        reason: 'a row on حسابي rendered with nothing inside it');
  }
}

void main() {
  testWidgets('the ordinary Account screen has no empty rows',
      (tester) async {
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
    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
        _app(AccountScreen(api: api, onToggleTheme: () {}), api, auth));
    await tester.pumpAndSettle();

    _expectNoEmptyRows(tester);
  });
}

// Sign-out is the last action on حسابي, and it still asks first.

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
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home, MockApiClient api) => AuthScope(
      auth: MockAuthService(latency: Duration.zero),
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

void main() {
  testWidgets('sign-out sits at the bottom and asks before it acts', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AccountScreen(api: api, onToggleTheme: () {}), api));
    await tester.pumpAndSettle();

    final Finder signOut = find.byKey(const Key('account-sign-out'));
    expect(signOut, findsOneWidget);

    // Nothing else on the page is below it.
    final double signOutY = tester.getTopLeft(signOut).dy;
    for (final Element element in find.byType(ElevatedButton).evaluate()) {
      final Finder other = find.byWidget(element.widget);
      if (find.byKey(const Key('account-sign-out')).evaluate().isEmpty) continue;
      if (other == signOut) continue;
      expect(tester.getTopLeft(other).dy, lessThanOrEqualTo(signOutY));
    }

    // The handler fires: the confirmation sheet is the proof, not a dead tap.
    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(find.text('سيتم الخروج من الحساب والعودة إلى شاشة الدخول. '
        'البيانات المحفوظة على هذا الجهاز تبقى كما هي، وستحتاج بيانات الدخول '
        'مرة أخرى. هل تريد المتابعة؟'), findsOneWidget);
    await tester.tap(find.text('لا'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-sign-out')), findsOneWidget);
  });
}

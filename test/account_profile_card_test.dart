// حسابي is a flat list of rows over a compact identity header: one row per
// function, and the edit screen owns the name, the phone and the photo.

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
import 'package:gym_reach/features/account/edit_profile_screen.dart';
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

void main() {
  testWidgets('the edit row opens the editor', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AccountScreen(api: api, onToggleTheme: () {}), api, auth));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-edit-profile')), findsOneWidget);
    // The clutter he named is gone: no home-gym row, no photo buttons here.
    expect(find.text('الجيم الأساسي'), findsNothing);
    expect(find.text('ضيف صورة'), findsNothing);
    expect(find.text('غيّر'), findsNothing);
    // The list is flat: one row per function, and no cards at all.
    expect(find.byType(SurfaceCard), findsNothing);

    await tester.tap(find.byKey(const Key('account-edit-profile')));
    await tester.pumpAndSettle();
    expect(find.byType(EditProfileScreen), findsOneWidget);
    // The editor is where the photo and the phone live.
    expect(find.text('غيّر الصورة'), findsOneWidget);
    expect(find.text('الموبايل'), findsOneWidget);
  });

  testWidgets('saving a new name shows on حسابي, cancelling changes nothing',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AccountScreen(api: api, onToggleTheme: () {}), api, auth));
    await tester.pumpAndSettle();
    final String before = (await api.currentMember()).name;

    await tester.tap(find.byKey(const Key('account-edit-profile')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'محمد سامي');
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();

    expect((await api.currentMember()).name, 'محمد سامي');

    // Reopen, change, then cancel: the stored name does not move.
    await tester.tap(find.byKey(const Key('account-edit-profile')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'اسم تاني');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect((await api.currentMember()).name, 'محمد سامي');
    expect(before.isNotEmpty, isTrue);
  });
}

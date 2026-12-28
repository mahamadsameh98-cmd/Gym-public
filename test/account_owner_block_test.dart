// The platform owner's block on حسابي: the door plus one searchable management
// list per kind. Anyone else does not see the block at all.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/account/account_screen.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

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

/// An owner is made by the build's code, once, on a signed-in account. It is
/// never the address: that was the hole.
const String _code = 'OWNER-CODE-1';

Future<MockAuthService> _signedInAs(String email, {bool owner = false}) async {
  final MockAuthService auth =
      MockAuthService(latency: Duration.zero, bootstrapCode: _code);
  await auth.signUp(
      email: email,
      password: 'Correct-Horse-9',
      name: 'صاحب الحساب',
      area: 'المعادي',
      city: 'القاهرة');
  if (owner) {
    await auth.claimOwner(_code);
  }
  return auth;
}

void main() {
  testWidgets('an owner sees the door and four management lists', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final MockAuthService auth =
        await _signedInAs('member@example.com', owner: true);
    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AccountScreen(api: api, onToggleTheme: () {}), api, auth));
    await tester.pumpAndSettle();

    // One row, and it opens the admin's front page. The four lists live
    // there, not on the member's own page.
    expect(find.byKey(const Key('account-admin-door')), findsOneWidget);
    expect(find.text('لوحة الإدارة'), findsOneWidget);
    expect(find.text('الجيمات'), findsNothing);

    await tester.tap(find.byKey(const Key('account-admin-door')));
    await tester.pumpAndSettle();
    expect(find.text('لوحة المنصة'), findsOneWidget);
  });

  // The hole the owner hit: the account the server names as super admin, on a
  // device nobody ever claimed as owner. The door asked only the device record,
  // so an account with the role saw an ordinary حسابي and no way in.
  testWidgets('a super admin sees the door without owning the device',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final MockAuthService auth = MockAuthService(
      latency: Duration.zero,
      superAdmins: <String>{'member@example.com'},
    );
    await auth.signUp(
        email: 'member@example.com',
        password: 'Correct-Horse-9',
        name: 'صاحب الحساب',
        area: 'المعادي',
        city: 'القاهرة');
    // What app.dart does with every session it sees.
    api.setSuperAdmin((await auth.current())!.isSuperAdmin);
    expect(await OwnerRecord().read(), isNull);

    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AccountScreen(api: api, onToggleTheme: () {}), api, auth));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-admin-door')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-admin-door')));
    await tester.pumpAndSettle();
    // The first admin call goes through: the role reaches the data layer.
    expect(find.text('لوحة المنصة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a non-owner sees no admin block at all', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // The device's owner is one account; the person looking at the screen is
    // another. That is the case this guards.
    await OwnerRecord().set('owner@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final MockAuthService auth = await _signedInAs('member@example.com');
    tester.view.physicalSize = const Size(430, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(AccountScreen(api: api, onToggleTheme: () {}), api, auth));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-admin-door')), findsNothing);
    expect(find.text('لوحة الإدارة'), findsNothing);
    expect(find.text('الجيمات'), findsNothing);
    expect(find.text('شركات المكملات'), findsNothing);
    // The application flow is not an admin shortcut and stays for everyone.
    expect(find.text('قدّم جيمك'), findsOneWidget);
  });
}

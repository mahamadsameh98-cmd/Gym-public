// Each chip counts its own set.
//
// The second chip row under the four doors is gone, and the nearby chip's
// number is counted over every gym we can measure, so tapping another chip
// cannot move it. That coupling is what made the count read 1 instead of 5.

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

Widget _app(MockApiClient api, MockAuthService auth) => AuthScope(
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
    );

Future<(MockApiClient, MockAuthService)> _member() async {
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
  await api.setActiveAccount('member@example.com', name: 'عضو');
  return (api, auth);
}

void main() {
  testWidgets('the nearby count does not move when favourites is tapped',
      (tester) async {
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (MockApiClient api, MockAuthService auth) = await _member();
    final int total = (await api.gyms()).length;
    expect(total, greaterThan(1));

    await tester.pumpWidget(_app(api, auth));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    final Finder nearby = find.textContaining('قريب منك');
    expect(nearby, findsOneWidget);
    expect(tester.widget<Text>(nearby).data, contains('$total'));

    // Tapping favourites narrows the list below, and must leave the nearby
    // chip's number alone.
    await tester.tap(find.textContaining('المفضلة').first);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(tester.widget<Text>(find.textContaining('قريب منك')).data,
        contains('$total'));
  });

  testWidgets('the second chip row is gone', (tester) async {
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final (MockApiClient api, MockAuthService auth) = await _member();
    await tester.pumpWidget(_app(api, auth));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    // The old row's wording, which counted the filtered list.
    expect(find.textContaining('جيم قريب'), findsNothing);
    // Favourites appears once, in the filter row, not twice.
    expect(find.textContaining('المفضلة'), findsOneWidget);
  });
}

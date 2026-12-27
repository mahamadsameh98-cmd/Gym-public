// The way back: the gyms he opened, most recent first, kept on the device.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/recently_viewed_store.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the list keeps the newest first, once each, and stays short', () async {
    final MemoryRecentlyViewedStore store = MemoryRecentlyViewedStore();
    await store.record('a');
    await store.record('b');
    await store.record('a');
    expect(await store.ids(), <String>['a', 'b']);

    for (int i = 0; i < 15; i++) {
      await store.record('g$i');
    }
    final List<String> ids = await store.ids();
    expect(ids.length, PrefsRecentlyViewedStore.limit);
    expect(ids.first, 'g14');
  });

  testWidgets('a gym he opened is on the home page when he comes back',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
      name: 'عضو',
      area: 'المعادي',
      city: 'القاهرة',
    );

    final MemoryRecentlyViewedStore recent = MemoryRecentlyViewedStore();
    await recent.record('iron-house');

    tester.view.physicalSize = const Size(1080, 3000);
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
                builder: (BuildContext context, Widget? child) =>
                    Directionality(
                  textDirection: TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
                home: CustomerHomeScreen(
                  api: api,
                  onOpenGym: (String _) {},
                  onOpenCoach: (String _) {},
                  onOpenAccount: () {},
                  recentlyViewed: recent,
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    expect(find.text('شوفتها قريب'), findsOneWidget);
  });
}

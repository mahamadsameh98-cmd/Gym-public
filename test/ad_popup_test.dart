// Where the full-screen ad stands in the shell: Premium never sees it, and the
// open counter is not even touched for a Premium account.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/ad_reveal_store.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/ads/full_screen_ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

Widget _shell(MockApiClient api) {
  return AuthScope(
    auth: MockAuthService(latency: Duration.zero),
    child: TokensScope(
      tokens: const NavyTokens(),
      child: SyncScope(
        engine: MockSyncEngine(latency: Duration.zero),
        child: PhotoScope(
          photo: ProfilePhoto(api),
          child: MaterialApp(
            theme: buildAppTheme(const NavyTokens()),
            home: AppShell(
              api: api,
              tab: ValueNotifier<int>(0),
              onToggleTheme: () {},
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester, MockApiClient api) async {
  await tester.pumpWidget(_shell(api));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));
}

void main() {
  testWidgets('a Premium account never sees the full-screen ad', (tester) async {
    // Every open would be due, so only the Premium rule can hold it back.
    SharedPreferences.setMockInitialValues(
        <String, Object>{'gymreach.ads.interval.v1': 1});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app');
    expect((await api.entitlements()).isPremium, isTrue,
        reason: 'the platform free period covers this account');

    await _open(tester, api);

    expect(find.byType(FullScreenAdScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    // The counter sits behind the Premium check: a Premium open is not an open
    // as far as the ad is concerned.
    expect(await AdRevealStore().opens('guest'), 0);
  });

  testWidgets('an owner account never sees it either', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'gymreach.ads.interval.v1': 1});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await _open(tester, api);
    expect(find.byType(FullScreenAdScreen), findsNothing);
  });

  test('the ad opens only on a non-Premium, due open', () async {
    // The shell's decision, in the order it makes it: Premium first, then the
    // interval. Written out here because no account in the demo is both
    // non-Premium and due, so the shell cannot be driven to the screen.
    bool shows({required bool premium, required int opens, int interval = 3}) =>
        !premium && AdRevealStore.shouldReveal(opens: opens, interval: interval);

    expect(shows(premium: true, opens: 3), isFalse);
    expect(shows(premium: false, opens: 2), isFalse);
    expect(shows(premium: false, opens: 3), isTrue);
    expect(shows(premium: false, opens: 4, interval: 4), isTrue);
  });
}

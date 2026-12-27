// Where the sponsored ad actually appears, for a fresh member and for the
// owner, and what the platform's own switch does to it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _headline = 'أسبوع مجاني لأول 20 مشترك';

Widget _shell(MockApiClient api) => AuthScope(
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

Future<void> _open(WidgetTester tester, MockApiClient api) async {
  await tester.pumpWidget(_shell(api));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// The full-screen ad is not in this file's path any more: it is gated and
/// Premium-exempt, and every account in the demo is Premium, so what is left
/// to check here is the in-page card, which Premium still sees.

void main() {
  testWidgets('a fresh member sees the in-page card', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('fresh@example.com', name: 'عضو جديد');
    await _open(tester, api);
    expect(find.text(_headline), findsOneWidget);
  });

  testWidgets('the owner account sees the same card', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app');
    await _open(tester, api);
    expect(find.text(_headline), findsOneWidget);
  });

  testWidgets('ending the ad from the platform hides it everywhere',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('fresh@example.com', name: 'عضو جديد');
    await api.endAd('AD-1');
    await _open(tester, api);
    expect(find.text(_headline), findsNothing);
  });
}

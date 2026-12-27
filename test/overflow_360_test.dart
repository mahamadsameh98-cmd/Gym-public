// Nothing overflows at the width a phone actually is.
//
// The audit found 39 of 123 screens overflowing at 360dp. This file pins the
// ones fixed so far, at 360 wide, where a RenderFlex overflow throws in a test
// rather than being quietly clipped on a phone.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: AuthScope(
        auth: MockAuthService(latency: Duration.zero),
        child: SyncScope(
          engine: MockSyncEngine(),
          child: MaterialApp(
            theme: buildAppTheme(const NavyTokens()),
            home: child,
          ),
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    // An overflow is reported as an exception in a test; fail on it here so a
    // regression is a red test and not a stripe nobody looked at.
    final Object? error = tester.takeException();
    if (error != null) {
      fail('overflow or error at 360dp: $error');
    }
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the sponsored sheet fits at 360dp', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app', name: 'محمد');
    await tester.pumpWidget(_harness(AppShell(
      api: api,
      tab: ValueNotifier<int>(0),
      onToggleTheme: () {},
    )));
    await _settle(tester);
    // The paid slot is the first card under the header, and it says so on it.
    expect(find.text('إعلان مدفوع'), findsWidgets);
    // The offers sit under it, past the fold on a 360-wide phone, so the test
    // scrolls to them instead of assuming they are on the first screen.
    final Finder page = find.byType(Scrollable).first;
    for (int i = 0; i < 8 && find.text('شوف العرض').evaluate().isEmpty; i++) {
      await tester.drag(page, const Offset(0, -300));
      await _settle(tester);
    }
    expect(find.text('شوف العرض'), findsOneWidget);
  });
}

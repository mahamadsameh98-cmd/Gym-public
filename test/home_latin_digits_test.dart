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

void main() {
  testWidgets('every number on Home uses latin digits', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    // One digit style on the screen: Latin, like every other figure in the
    // app. Arabic-Indic digits in a time or a price read as a different app.
    final RegExp arabicIndic = RegExp(r'[\u0660-\u0669\u06F0-\u06F9]');
    final List<String> offenders = <String>[
      for (final Text t in tester.widgetList<Text>(find.byType(Text)))
        if (t.data != null && arabicIndic.hasMatch(t.data!)) t.data!,
    ];
    expect(offenders, isEmpty,
        reason: 'Arabic-Indic digits on Home: $offenders');
  });
}

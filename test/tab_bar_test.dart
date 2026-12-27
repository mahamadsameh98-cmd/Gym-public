import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/my_progress_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/bottom_nav.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the bar is five doors, in his order', () {
    expect(AppBottomNav.labels, <String>[
      'الرئيسية',
      'تقدّمي',
      'استكشف',
      'الرسائل',
      'حسابي',
    ]);
    expect(AppBottomNav.icons.length, 5);
  });

  testWidgets('the second tab is progress, and it opens it',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero)
      ..grant(Grant.premium);
    final ValueNotifier<int> tab = ValueNotifier<int>(1);
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: AuthScope(
        auth: MockAuthService(),
        child: MaterialApp(
          theme: buildAppTheme(tokens),
          builder: (BuildContext _, Widget? child) =>
              Directionality(textDirection: TextDirection.rtl, child: child!),
          home: AppShell(api: api, tab: tab, onToggleTheme: () {}),
        ),
      ),
    ));
    for (int i = 0; i < 6; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 60));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byType(MyProgressScreen), findsOneWidget);
    for (final String label in AppBottomNav.labels) {
      expect(find.text(label), findsWidgets, reason: '$label should be a tab');
    }
    // Neither the calendar tab nor the notices tab is a door any more.
    expect(find.text('التقويم'), findsNothing);
    expect(find.text('الوارد'), findsNothing);
  });
}

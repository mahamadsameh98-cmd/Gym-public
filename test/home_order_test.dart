// The home page reads top to bottom: the banner, the four doors, the two
// chips, then the gyms. His own numbers are not here: visits are in «تقدّمي»
// and his membership is on his card.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/coaches/coaches_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: AuthScope(
        auth: MockAuthService(latency: Duration.zero),
        child: SyncScope(
          engine: MockSyncEngine(),
          child: MaterialApp(
            theme: buildAppTheme(const NavyTokens()),
            home: home,
          ),
        ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('the four doors and the two chips, and none of his numbers',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app', name: 'محمد');

    await tester.pumpWidget(_app(AppShell(
      api: api,
      tab: ValueNotifier<int>(0),
      onToggleTheme: () {},
    )));
    await _settle(tester);

    // Four doors, in his order, and the combined one is its own door.
    expect(find.text('جيم'), findsWidgets);
    expect(find.text('سعراتي'), findsWidgets);
    expect(find.text('تغذية وتدريب'), findsOneWidget);
    expect(find.text('مكملات'), findsWidgets);
    expect(find.text('قريباً'), findsOneWidget);

    // The paid slot is labelled as one, above the doors.
    expect(find.text('إعلان مدفوع'), findsWidgets);

    // One filter row: the map, the nearby count and favourites, each counting
    // its own set.
    expect(find.textContaining('المفضلة'), findsWidgets);
    expect(find.textContaining('قريب منك'), findsWidgets);

    // His own numbers are not on home any more.
    expect(find.text('زيارة الشهر ده'), findsNothing);
    expect(find.text('لسه ما دخلتش جيم'), findsNothing);
    expect(find.text('معندكش اشتراك شغال'), findsNothing);
  });

  testWidgets('one door, two rooms: trainers and nutritionists stay apart',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app', name: 'محمد');

    // One screen behind the door, with a segment each: the trainers first,
    // and the nutritionists one tap away. There used to be a second screen
    // for the same two people, and it was the worse one.
    await tester.pumpWidget(_app(CoachesScreen(api: api)));
    await _settle(tester);

    expect(find.text('كلهم متحققين من شهاداتهم'), findsOneWidget);
    expect(find.textContaining('مدربين'), findsWidgets);

    // The chip reads «تغذية · 2», so the title «تغذية وتدريب» is not it.
    await tester.tap(find.textContaining('تغذية · '));
    await _settle(tester);
    // The nutrition room lists the nutritionist, and not the coaches.
    expect(find.text('سارة منير'), findsWidgets);
    expect(find.text('أحمد شعبان'), findsNothing);
  });
}

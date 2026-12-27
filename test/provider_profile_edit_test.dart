// The profile is editable in place, and only by the account it belongs to: a
// member, and a provider looking at somebody else's page, see no camera mark.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/coaches/coach_profile_screen.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> expectMarks(WidgetTester tester, Widget page,
      {required bool owner}) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(page));
    await _settle(tester);
    expect(find.byKey(const Key('profile-edit-cover')),
        owner ? findsOneWidget : findsNothing);
  }

  testWidgets('a member sees no camera mark on a gym page', (WidgetTester t) async {
    await expectMarks(
      t,
      GymProfileScreen(api: MockApiClient(latency: Duration.zero), gymId: 'iron-house'),
      owner: false,
    );
  });

  testWidgets('the gym sees the camera mark on its own page', (WidgetTester t) async {
    await expectMarks(
      t,
      GymProfileScreen(
        api: MockApiClient(latency: Duration.zero),
        gymId: 'iron-house',
        viewerProviderId: 'iron-house',
      ),
      owner: true,
    );
  });

  testWidgets('another provider sees a read-only gym page', (WidgetTester t) async {
    await expectMarks(
      t,
      GymProfileScreen(
        api: MockApiClient(latency: Duration.zero),
        gymId: 'iron-house',
        viewerProviderId: 'gym-24',
      ),
      owner: false,
    );
  });

  testWidgets('the coach sees the camera mark on his own page', (WidgetTester t) async {
    await expectMarks(
      t,
      CoachProfileScreen(
        api: MockApiClient(latency: Duration.zero),
        coachId: 'n-sara',
        viewerProviderId: 'n-sara',
      ),
      owner: true,
    );
  });

  testWidgets('a member sees no camera mark on a coach page', (WidgetTester t) async {
    await expectMarks(
      t,
      CoachProfileScreen(api: MockApiClient(latency: Duration.zero), coachId: 'n-sara'),
      owner: false,
    );
  });
}

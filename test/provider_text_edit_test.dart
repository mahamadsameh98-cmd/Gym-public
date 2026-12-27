// What the provider types on his own page is what a member reads on it, and
// only his own account can open that editor.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/provider_text_store.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(theme: buildAppTheme(const NavyTokens()), home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the words he sets are what his page and a member both read', () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      providerTextStore: MemoryProviderTextStore(),
    );
    await api.setProviderText('iron-house',
        name: 'أيرون هاوس بلس', headline: 'حديد وكارديو وملاكمة', bio: 'وصف جديد');
    final profile = await api.gymProfile('iron-house');
    expect(profile.gym.name, 'أيرون هاوس بلس');
    expect(profile.gym.specialties, 'حديد وكارديو وملاكمة');
    expect(profile.about, 'وصف جديد');
  });

  test('a coach keeps his own words separately from his record', () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      providerTextStore: MemoryProviderTextStore(),
    );
    final before = await api.coach('n-sara');
    await api.setProviderText('n-sara', name: 'سارة منير حسن');
    final after = await api.coach('n-sara');
    expect(after!.name, 'سارة منير حسن');
    // Everything the provider did not type is still his record.
    expect(after.headline, before!.headline);
    expect(after.bio, before.bio);
    expect(after.pricePerSession, before.pricePerSession);
  });

  testWidgets('the pencils are the owner\'s only, and they sit on the elements',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(
        _app(GymProfileScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);
    expect(find.byKey(const Key('profile-edit-name')), findsNothing);
    expect(find.byKey(const Key('profile-edit-headline')), findsNothing);

    await tester.pumpWidget(_app(GymProfileScreen(
      api: api,
      gymId: 'iron-house',
      viewerProviderId: 'iron-house',
    )));
    await _settle(tester);
    // The owner gets a pencil on each element he owns, on the page itself.
    expect(find.byKey(const Key('profile-edit-name')), findsOneWidget);
    expect(find.byKey(const Key('profile-edit-headline')), findsOneWidget);
    expect(find.byKey(const Key('profile-edit-cover')), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget home) {
  const AppTokens t = NavyTokens();
  return TokensScope(
    tokens: t,
    child: MaterialApp(theme: buildAppTheme(t), home: home),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the identity fields stay empty unless a gym fills them', () {
    const Gym gym = Gym(
      id: 'g',
      name: 'جيم',
      specialties: 'حديد',
      rating: 4,
      reviews: 1,
      distanceKm: 1,
      dayPrice: 50,
      monthPrice: 500,
    );
    const GymProfile profile = GymProfile(
      gym: gym,
      about: '',
      branches: <GymBranch>[],
      amenities: <Amenity>[],
    );
    expect(profile.gymType, isEmpty);
    expect(profile.contactPhone, isEmpty);
    expect(profile.socialUrl, isEmpty);
    // Editing the words on the page does not invent a type or a number.
    final GymProfile edited = profile.copyWithText(name: 'اسم تاني');
    expect(edited.gymType, isEmpty);
    expect(edited.contactPhone, isEmpty);
  });

  testWidgets('a women-only gym says so, from its own row',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(
      _host(GymProfileScreen(api: api, gymId: 'fit-zone')),
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('نساء فقط'), findsOneWidget);
  });

  testWidgets('a gym that is not women-only does not claim to be',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(
      _host(GymProfileScreen(api: api, gymId: 'iron-house')),
    );
    await _settle(tester);
    expect(find.text('نساء فقط'), findsNothing);
  });
}

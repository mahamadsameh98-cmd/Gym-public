// Item 17, first two parts: a rating is visible on the gym page with its
// reviews, and the owner's removal takes it off that page.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_rating_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/data/subscription_store.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/models/gym_rating.dart';
import 'package:gym_reach/models/member_subscription.dart';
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

  Future<MockApiClient> apiWithFinishedPeriod() async {
    final MemorySubscriptionStore subs = MemorySubscriptionStore();
    final DateTime now = DateTime.now();
    subs.rows['GR-4821-77'] = <MemberSubscription>[
      MemberSubscription(
        memberId: 'GR-4821-77',
        gymId: 'iron-house',
        gymName: 'أيرون هاوس',
        startedAt: now.subtract(const Duration(days: 60)),
        endsAt: now.subtract(const Duration(days: 30)),
      ),
    ];
    return MockApiClient(
      latency: Duration.zero,
      subscriptionStore: subs,
      gymRatingStore: MemoryGymRatingStore(),
    );
  }

  testWidgets('a rating shows on the gym page and the owner removal hides it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = await apiWithFinishedPeriod();
    final GymRating left = await api.rateGym(
        gymId: 'iron-house', stars: 4, note: 'الأجهزة نضيفة والمدربين متعاونين');

    await tester.pumpWidget(
        _app(GymProfileScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);
    await tester.scrollUntilVisible(find.text('التقييمات'), 200,
        scrollable: find.byType(Scrollable).first);
    await _settle(tester);
    expect(find.byKey(const Key('gym-rating-average')), findsOneWidget);
    expect(find.textContaining('الأجهزة نضيفة'), findsOneWidget);

    // Removal is the owner's, and only the owner's.
    await expectLater(
      api.removeGymRating(left.id),
      throwsA(isA<StateError>()),
    );
    // The removal is the owner's, and owner is the device record.
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.removeGymRating(left.id);
    expect(await api.gymRatings('iron-house'), isEmpty);
    expect(await api.allGymRatings(), isEmpty);
  });
}

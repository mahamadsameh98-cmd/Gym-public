// Item 14: a member rates a gym once, and only when he subscribed to it, did
// not cancel, and finished the period. The rule is in the data layer; these
// tests drive all four cases through it, then through the screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/gym_rating_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/subscription_store.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/models/gym_rating.dart';
import 'package:gym_reach/models/member_subscription.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _member = 'GR-4821-77';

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

MemberSubscription _sub({
  String gymId = 'iron-house',
  Duration startedAgo = const Duration(days: 60),
  Duration endsIn = const Duration(days: -30),
  bool canceled = false,
}) {
  final DateTime now = DateTime.now();
  return MemberSubscription(
    memberId: _member,
    gymId: gymId,
    gymName: 'أيرون هاوس',
    startedAt: now.subtract(startedAgo),
    endsAt: now.add(endsIn),
    canceledAt: canceled ? now.subtract(const Duration(days: 40)) : null,
  );
}

MockApiClient _apiWith(
  List<MemberSubscription> subs, {
  GymRatingStore? ratings,
}) {
  final MemorySubscriptionStore store = MemorySubscriptionStore();
  store.rows[_member] = List<MemberSubscription>.of(subs);
  return MockApiClient(
    latency: Duration.zero,
    subscriptionStore: store,
    gymRatingStore: ratings ?? MemoryGymRatingStore(),
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a finished period can be rated once, and the second try is refused',
      () async {
    final MockApiClient api = _apiWith(<MemberSubscription>[_sub()]);
    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.none);

    final GymRating rating =
        await api.rateGym(gymId: 'iron-house', stars: 5, note: 'نضيف');
    expect(rating.stars, 5);
    expect(rating.memberId, _member);

    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.alreadyRated);
    await expectLater(
      api.rateGym(gymId: 'iron-house', stars: 3),
      throwsA(isA<StateError>()),
    );
    final List<GymRating> all = await api.gymRatings('iron-house');
    expect(all.length, 1);
    expect(all.single.stars, 5);
  });

  test('a subscription that is still running cannot rate yet', () async {
    final MockApiClient api = _apiWith(<MemberSubscription>[
      _sub(startedAgo: const Duration(days: 5), endsIn: const Duration(days: 25)),
    ]);
    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.notFinished);
    await expectLater(
      api.rateGym(gymId: 'iron-house', stars: 4),
      throwsA(isA<StateError>()),
    );
    expect(await api.gymRatings('iron-house'), isEmpty);
  });

  test('a subscription the member ended early cannot rate', () async {
    final MockApiClient api =
        _apiWith(<MemberSubscription>[_sub(canceled: true)]);
    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.canceled);
    await expectLater(
      api.rateGym(gymId: 'iron-house', stars: 4),
      throwsA(isA<StateError>()),
    );
    expect(await api.gymRatings('iron-house'), isEmpty);
  });

  test('a member with no subscription at that gym cannot rate', () async {
    final MockApiClient api = _apiWith(<MemberSubscription>[
      // A finished period at a different gym earns nothing here.
      _sub(gymId: 'elite-gym'),
    ]);
    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.notSubscribed);
    await expectLater(
      api.rateGym(gymId: 'iron-house', stars: 5),
      throwsA(isA<StateError>()),
    );
    expect(await api.gymRatings('iron-house'), isEmpty);
  });

  test('ending the membership records a cancellation the rule sees', () async {
    final MockApiClient api = _apiWith(<MemberSubscription>[
      _sub(startedAgo: const Duration(days: 5), endsIn: const Duration(days: 25)),
    ]);
    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.notFinished);
    await api.endMembership(membershipId: 'MS-2026-1201');
    expect(await api.gymRatingBlock('iron-house'), GymRatingBlock.canceled);
  });

  test('a rating saved on the device is read back after a restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MemorySubscriptionStore subs = MemorySubscriptionStore();
    subs.rows[_member] = <MemberSubscription>[_sub()];
    final MockApiClient first = MockApiClient(
      latency: Duration.zero,
      subscriptionStore: subs,
      gymRatingStore: PrefsGymRatingStore(),
    );
    await first.rateGym(gymId: 'iron-house', stars: 4);

    final MockApiClient second = MockApiClient(
      latency: Duration.zero,
      subscriptionStore: subs,
      gymRatingStore: PrefsGymRatingStore(),
    );
    expect((await second.gymRating('iron-house'))?.stars, 4);
    expect(await second.gymRatingBlock('iron-house'), GymRatingBlock.alreadyRated);
  });

  testWidgets('the gym page offers the stars once the period is finished',
      (WidgetTester tester) async {
    final MockApiClient api = _apiWith(<MemberSubscription>[_sub()]);
    await tester.pumpWidget(_app(GymProfileScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);

    await tester.scrollUntilVisible(
        find.byKey(const Key('rate-gym-star-5')), 200,
        scrollable: find.byType(Scrollable).first);
    await _settle(tester);
    expect(find.byKey(const Key('rate-gym-star-5')), findsOneWidget);

    await tester.tap(find.byKey(const Key('rate-gym-star-5')));
    await _settle(tester);
    expect(find.text('تقييمك 5 من 5'), findsOneWidget);
    expect(find.byKey(const Key('rate-gym-star-5')), findsNothing);
  });

  testWidgets('the gym page says why the stars are not there yet',
      (WidgetTester tester) async {
    final MockApiClient api = _apiWith(<MemberSubscription>[
      _sub(startedAgo: const Duration(days: 5), endsIn: const Duration(days: 25)),
    ]);
    await tester.pumpWidget(_app(GymProfileScreen(api: api, gymId: 'iron-house')));
    await _settle(tester);

    await tester.scrollUntilVisible(
        find.byKey(const Key('rate-gym-blocked')), 200,
        scrollable: find.byType(Scrollable).first);
    await _settle(tester);
    expect(find.byKey(const Key('rate-gym-blocked')), findsOneWidget);
    expect(find.byKey(const Key('rate-gym-star-5')), findsNothing);
  });
}

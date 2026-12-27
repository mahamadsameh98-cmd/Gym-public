import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_rating_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_reviews_screen.dart';
import 'package:gym_reach/models/gym_rating.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A rating on the gym, put there the way a member's rating would be, so the
/// gym has something to answer.
Future<MockApiClient> _apiWithReview() async {
  final MemoryGymRatingStore store = MemoryGymRatingStore();
  await store.add(GymRating(
    id: 'RT-1',
    gymId: 'iron-house',
    memberId: 'm-1',
    memberName: 'كريم فؤاد',
    stars: 4,
    note: 'الفرع نضيف والأجهزة كويسة.',
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
  ));
  return MockApiClient(latency: Duration.zero, gymRatingStore: store);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the gym answers a review, and can take the answer back', () async {
    final MockApiClient api = await _apiWithReview();
    final List<GymRating> before = await api.gymRatings('iron-house');
    expect(before, isNotEmpty, reason: 'the gym has one review to answer');

    final GymRating answered = await api.replyToGymRating(
      ratingId: before.first.id,
      reply: 'شكراً يا كابتن، مستنيينك تاني.',
    );
    expect(answered.replied, isTrue);

    final List<GymRating> after = await api.gymRatings('iron-house');
    final GymRating stored =
        after.firstWhere((GymRating r) => r.id == before.first.id);
    expect(stored.ownerReply, 'شكراً يا كابتن، مستنيينك تاني.');
    expect(stored.repliedAt, isNotNull);

    final GymRating cleared =
        await api.replyToGymRating(ratingId: before.first.id, reply: '');
    expect(cleared.replied, isFalse);
    expect(cleared.repliedAt, isNull);
  });

  test('a reply survives being written to the store and read back', () async {
    final GymRating round = GymRating.fromJson(
      <String, dynamic>{
        'id': 'r1',
        'gymId': 'iron-house',
        'memberId': 'm-1',
        'stars': 4,
        'createdAt': DateTime.now().toIso8601String(),
        'ownerReply': 'أهلاً بيك.',
        'repliedAt': DateTime.now().toIso8601String(),
      },
    )!;
    expect(round.replied, isTrue);
  });

  testWidgets('the owner writes an answer on the reviews screen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = await _apiWithReview();
    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: GymReviewsScreen(api: api, gymId: 'iron-house'),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(find.text('تقييمات الأعضاء'), findsOneWidget);
    final Finder answer = find.text('رد على التقييم').first;
    expect(answer, findsOneWidget);
    await tester.tap(answer);
    await tester.pumpAndSettle();
    expect(find.text('رد الجيم'), findsOneWidget);
  });
}

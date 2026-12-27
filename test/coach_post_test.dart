// A post's reactions are not the coach's rating.
//
// A member picks one emoji; picking another replaces it; picking the same one
// again takes it back. Nothing about it touches the 1-to-5 rating.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/coach_post.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('one reaction per member, replaceable and takeable back', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<CoachPost> posts = await api.coachPosts('c-ahmed');
    expect(posts, isNotEmpty);
    final CoachPost post = posts.first;
    expect(post.mine, isNull);
    final int before = post.total;

    final CoachPost fired = await api.reactToPost(post.id, '🔥');
    expect(fired.mine, '🔥');
    expect(fired.total, before + 1);

    // Picking another replaces the first, it does not add a second.
    final CoachPost strong = await api.reactToPost(post.id, '💪');
    expect(strong.mine, '💪');
    expect(strong.total, before + 1);

    // Picking the same one again takes it back.
    final CoachPost taken = await api.reactToPost(post.id, '💪');
    expect(taken.mine, isNull);
    expect(taken.total, before);
  });

  test('the line shows the two most-picked emoji', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final CoachPost post = (await api.coachPosts('c-ahmed')).first;
    expect(post.topTwo.length, lessThanOrEqualTo(2));
    expect(post.topTwo.first, '🔥');
  });

  test('a post belongs to the coach who wrote it', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    expect(await api.coachPosts('c-mona'), isEmpty);
  });
}

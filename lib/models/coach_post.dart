/// A post a coach writes on his own profile: his words, his two pictures, and
/// the reactions members left on it.
///
/// It is not his rating. His rating is 1 to 5 from members who trained with
/// him, averaged, and it draws the star row under his name. A post's stars are
/// a like count, open to any member, and they say nothing about how good he
/// is. The two are drawn differently on purpose: the rating is five stars, the
/// post is one star and a number.
class CoachPost {
  const CoachPost({
    required this.id,
    required this.coachId,
    required this.caption,
    this.beforeImage,
    this.afterImage,
    this.reactions = const <String, int>{},
    this.mine,
    this.at,
  });

  /// The five a member can pick from. Emoji only, no words: a word would be a
  /// claim the app makes about the picture, and the picture is his.
  static const List<String> choices = <String>['🔥', '💪', '👏', '❤️', '🤯'];

  final String id;
  final String coachId;

  /// His own words, printed under his name. The app writes none of this and
  /// makes no claim about the pictures.
  final String caption;

  /// The two pictures, before and after. Null in a harness, where the layout
  /// is what is being looked at.
  final String? beforeImage;
  final String? afterImage;

  /// How many members picked each emoji.
  final Map<String, int> reactions;

  /// The one this member picked, if any. One choice, and it replaces the last
  /// one, the way a reaction does everywhere else.
  final String? mine;

  /// Everyone's reactions, added up.
  int get total => reactions.values.fold(0, (int a, int b) => a + b);

  /// The two emoji most members picked, most first, for the line on the post.
  List<String> get topTwo {
    final List<MapEntry<String, int>> rows = reactions.entries
        .where((MapEntry<String, int> e) => e.value > 0)
        .toList()
      ..sort((MapEntry<String, int> a, MapEntry<String, int> b) =>
          b.value.compareTo(a.value));
    return <String>[for (final MapEntry<String, int> e in rows.take(2)) e.key];
  }

  final DateTime? at;

  CoachPost copyWith({Map<String, int>? reactions, String? mine, bool clearMine = false}) =>
      CoachPost(
        id: id,
        coachId: coachId,
        caption: caption,
        beforeImage: beforeImage,
        afterImage: afterImage,
        reactions: reactions ?? this.reactions,
        mine: clearMine ? null : (mine ?? this.mine),
        at: at,
      );
}

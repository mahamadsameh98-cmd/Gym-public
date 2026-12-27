import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../../data/auth/guest_scope.dart';
import '../auth/register_gate.dart';

import '../../data/api_client.dart';
import '../../models/coach.dart';
import '../../models/coach_post.dart';
import '../../models/provider_price.dart';
import '../dashboards/provider_prices_screen.dart';
import '../../models/provider_dashboard.dart';
import '../community/community_screen.dart';
import '../nutrition/nutrition_follow_up_screen.dart';
import '../../theme/app_theme.dart';
import '../../util/format.dart';
import '../../util/profile_image.dart';
import '../../theme/gym_icons.dart';
import '../../theme/surfaces.dart';
import '../../widgets/glow_mark.dart';
import '../../theme/tokens.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/profile_hero.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/rating_stars.dart';
import '../../widgets/inline_edit.dart';
import '../../widgets/provider_text_sheet.dart';
import '../../widgets/sticky_price_bar.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// One provider, in full, as a profile rather than a product page.
///
/// The shape is the one he pointed at: a cover across the top with the round
/// photo overlapping it, the name and its verification mark on one line, the
/// short line he writes under it, the longer description, the people who rated
/// him with what they said, and only then the price. The cover and the photo
/// are the provider's own, set from his dashboard: this page shows them and
/// never offers to change them, because the member reading it is not the owner
/// of that profile.
class CoachProfileScreen extends StatefulWidget {
  const CoachProfileScreen({
    super.key,
    required this.api,
    required this.coachId,
    this.viewerProviderId,
  });

  final ApiClient api;
  final String coachId;

  /// The provider this device is signed in as, when it is a provider. The page
  /// is editable only when it is this coach's own: a member, and a provider
  /// looking at somebody else's page, see the same read-only page.
  final String? viewerProviderId;

  @override
  State<CoachProfileScreen> createState() => _CoachProfileScreenState();
}

class _CoachProfileScreenState extends State<CoachProfileScreen> {
  late Future<Coach?> _coach = widget.api.coach(widget.coachId);
  late Future<Uint8List?> _photo = widget.api.coachPhoto(widget.coachId);
  late Future<Uint8List?> _cover = widget.api.providerCover(widget.coachId);
  /// Whether this member may rate this provider. He may, only if he has used
  /// him: a finished session with this coach, a visit or a membership at this
  /// gym. A member who has not gets the reviews and no button.
  late Future<bool> _canRate = widget.api.canRateProvider(widget.coachId);
  late Future<List<CoachReview>> _reviews =
      widget.api.coachReviews(widget.coachId);

  /// The page's scroll and the price card's place on it, so the price bar can
  /// get out of the way while the card itself is on screen.
  final ScrollController _scroll = ScrollController();
  final GlobalKey _priceKey = GlobalKey();

  /// Bumped on every scroll of the page, so the price bar can look at where
  /// the price card actually is instead of assuming.
  final ValueNotifier<double> _scrollTick = ValueNotifier<double>(0);

  /// The owner's own dashboard, for the one switch that governs his photo.
  Future<ProviderDashboard>? _dash;

  bool get _isOwner => widget.viewerProviderId == widget.coachId;

  @override
  void initState() {
    super.initState();
    if (_isOwner) {
      _dash = widget.api.providerDashboard(widget.coachId);
    }
  }

  Future<void> _editCover() async {
    final Uint8List? picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) {
      return;
    }
    await widget.api.setProviderCover(widget.coachId, picked);
    if (!mounted) {
      return;
    }
    setState(() => _cover = widget.api.providerCover(widget.coachId));
  }

  Future<void> _editText(Coach c) async {
    final bool saved = await editProviderText(
      context,
      api: widget.api,
      providerId: widget.coachId,
      name: c.name,
      headline: c.headline,
      bio: c.bio,
    );
    if (saved && mounted) {
      _reload();
    }
  }

  Future<void> _editPhoto() async {
    final Uint8List? picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) {
      return;
    }
    await widget.api.setProviderPhoto(widget.coachId, picked);
    if (!mounted) {
      return;
    }
    setState(() => _photo = widget.api.coachPhoto(widget.coachId));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _coach = widget.api.coach(widget.coachId);
      _photo = widget.api.coachPhoto(widget.coachId);
      _cover = widget.api.providerCover(widget.coachId);
      _reviews = widget.api.coachReviews(widget.coachId);
    });
  }

  /// A member rates the provider he trained with. The average is computed from
  /// these reviews, so nothing appears until somebody actually leaves one.
  Future<void> _rate() async {
    final AppTokens t = TokensScope.of(context);
    int picked = 0;
    final TextEditingController note = TextEditingController();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
        content: StatefulBuilder(
          builder: (BuildContext context, StateSetter setDialog) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('قيّم ${widget.coachId.isEmpty ? '' : 'المدرب'}',
                    style: AppText.title(t, size: 18)),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    for (int i = 1; i <= 5; i++)
                      IconButton(
                        onPressed: () => setDialog(() => picked = i),
                        icon: Icon(
                          i <= picked ? Icons.star : Icons.star_border,
                          color: t.accent,
                        ),
                      ),
                  ],
                ),
                TextField(
                  key: const Key('review-note'),
                  controller: note,
                  maxLines: 3,
                  style: AppText.body(t, size: 13),
                  decoration: InputDecoration(
                    hintText: 'اكتب حاجة تفيد اللي بعده (اختياري)',
                    hintStyle: AppText.meta(t, size: 13),
                  ),
                ),
              ],
            );
          },
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text('إلغاء', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(picked > 0),
            child: Text('احفظ', style: TextStyle(color: t.action)),
          ),
        ],
      ),
    );
    if (ok != true || picked == 0) {
      note.dispose();
      return;
    }
    await widget.api.rateCoach(widget.coachId, picked, note: note.text);
    note.dispose();
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: Container(
        // The page itself is a gradient, not a flat fill: deepest at the bottom,
        // with a trace of emerald at the top so the hero sits on something.
        decoration: BoxDecoration(gradient: AppSurfaces.pageGradient(t)),
        child: SafeArea(
        bottom: false,
        child: FutureBuilder<Coach?>(
          future: _coach,
          builder: (BuildContext context, AsyncSnapshot<Coach?> snap) {
            final Coach? c = snap.data;
            if (c == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _coach = widget.api.coach(widget.coachId);
                }),
              );
            }
            return Stack(
              children: <Widget>[
                NotificationListener<ScrollNotification>(
                  onNotification: (ScrollNotification n) {
                    _scrollTick.value = n.metrics.pixels;
                    return false;
                  },
                  child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.only(bottom: 104),
                  children: <Widget>[
                    _hero(c),
                    // The long description he writes himself.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.md,
                        AppSpace.lg,
                        0,
                      ),
                      // The paragraph edits where it is written, with its own
                      // pencil: the owner never leaves the page to change it.
                      child: InlineEdit(
                        value: c.bio,
                        label: 'الوصف',
                        enabled: _isOwner,
                        multiline: true,
                        maxLines: 6,
                        emptyHint: 'اكتب عن نفسك',
                        textStyle: AppText.body(t, size: 13),
                        pencilKey: const Key('profile-edit-bio'),
                        fieldKey: const Key('profile-field-bio'),
                        onSave: (String v) =>
                            widget.api.setProviderText(widget.coachId, bio: v),
                      ),
                    ),
                    if (c.tags.isNotEmpty || _isOwner)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg,
                          AppSpace.md,
                          AppSpace.lg,
                          0,
                        ),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            for (final String tag in c.tags)
                              Tag(label: tag, tone: TagTone.neutral),
                            // The chips are his too, edited as one line of
                            // comma-separated words: a chip grid with a pencil
                            // per chip is a form, and a form is what he asked
                            // not to have.
                            if (_isOwner)
                              InlineEdit(
                                value: c.tags.join('، '),
                                label: 'التخصصات',
                                enabled: true,
                                emptyHint: 'ضيف تخصصاتك',
                                pencilKey: const Key('profile-edit-tags'),
                                fieldKey: const Key('profile-field-tags'),
                                onSave: (String v) => widget.api.setProviderTags(
                                  widget.coachId,
                                  v
                                      .split(RegExp(r'[،,]'))
                                      .map((String w) => w.trim())
                                      .where((String w) => w.isNotEmpty)
                                      .toList(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    // What the admin checked, small and high on the page: a
                    // check and a line per paper. A provider with no papers
                    // shows no box at all - the section is absent, not empty.
                    if (c.certificates.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg,
                          AppSpace.md,
                          AppSpace.lg,
                          0,
                        ),
                        child: Column(
                          key: const Key('coach-papers'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            for (final String paper in c.certificates)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: <Widget>[
                                    // A paper he holds: a mark that says
                                    // something, so it gets the light.
                                    GlowMark(
                                      icon: Icons.verified_outlined,
                                      size: 22,
                                      iconSize: 13,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        paper,
                                        style: AppText.meta(t, size: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    // What members said: the first four, then the way to the
                    // rest. No heading over them - the stars under his name
                    // are the heading now.
                    _ReviewCards(
                      reviews: _reviews,
                      onSeeAll: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) => CoachReviewsScreen(
                            api: widget.api,
                            coachId: widget.coachId,
                          ),
                        ),
                      ),
                    ),
                    // His own posts, under the reviews: his words and his two
                    // pictures. The reactions on a post are not his score.
                    _Posts(api: widget.api, coachId: widget.coachId),
                    // The price, last, where a profile puts it.
                    Padding(
                      key: _priceKey,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.lg,
                        AppSpace.lg,
                        0,
                      ),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(_priceLabel(c),
                                      style: AppText.h1(t, size: 22)),
                                ),
                                if (_isOwner)
                                  // The price has its own screen already; the
                                  // pencil takes him there instead of inventing
                                  // a second place to set the same number.
                                  IconButton(
                                    key: const Key('coach-edit-price'),
                                    tooltip: 'عدّل سعرك',
                                    icon: GymIcon(GymIcons.edit,
                                        size: 16, color: t.textMuted),
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (BuildContext _) =>
                                            ProviderPricesScreen(
                                          providerId: widget.coachId,
                                          defaultUnit: c.specialty ==
                                                  CoachSpecialty.nutritionist
                                              ? PriceUnit.month
                                              : PriceUnit.session,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.specialty == CoachSpecialty.nutritionist
                                  ? 'اشتراك شهري · خطة ومتابعة'
                                  : 'الجلسة شاملة المتابعة',
                              style: AppText.meta(t, size: 13),
                            ),
                            const SizedBox(height: AppSpace.md),
                            AppButton(
                              key: const Key('coach-subscribe'),
                              label: c.specialty == CoachSpecialty.nutritionist
                                  ? 'اشترك'
                                  : 'انضم لمجتمعه',
                              onPressed: () => _open(c),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                ),
                // The price bar stays within reach the whole way down, and
                // gets out of the way when the price card itself is on screen.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: StickyPriceBar(
                    controller: _scroll,
                    cardKey: _priceKey,
                    label: _priceLabel(c),
                    cta: c.specialty == CoachSpecialty.nutritionist
                        ? 'اشترك'
                        : 'انضم لمجتمعه',
                    onTap: () => _open(c),
                    buttonKey: const Key('coach-subscribe-bar'),
                    tick: _scrollTick,
                  ),
                ),
              ],
            );
          },
        ),
      ),
      ),
    );
  }

  /// The top of the page, with the owner's camera marks only for the owner.
  /// The stars under his name, built only from reviews that exist.
  ///
  /// A provider nobody has rated yet gets nothing here: not five empty stars,
  /// which read as a zero, and not a number, which would be a figure nothing
  /// computed. The button to rate is here too, and only for a member the app
  /// knows trained with him.
  Widget _heroRating() {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<CoachReview>>(
      future: _reviews,
      builder:
          (BuildContext context, AsyncSnapshot<List<CoachReview>> snap) {
        final List<CoachReview> rows = snap.data ?? const <CoachReview>[];
        if (rows.isEmpty) {
          return const SizedBox.shrink();
        }
        final double average = rows
                .map((CoachReview r) => r.stars)
                .reduce((int a, int b) => a + b) /
            rows.length;
        return FutureBuilder<bool>(
          future: _canRate,
          builder: (BuildContext context, AsyncSnapshot<bool> gate) {
            final bool can = gate.data ?? false;
            return Row(
              key: const Key('coach-hero-stars'),
              children: <Widget>[
                RatingStars(value: average, size: 14),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${average.toStringAsFixed(1)} · '
                    '${countLabel(rows.length, 'تقييمات', 'تقييم', 'تقييمين')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta(t, size: 12),
                  ),
                ),
                if (can) ...<Widget>[
                  const SizedBox(width: 10),
                  GestureDetector(
                    key: const Key('coach-rate-again'),
                    onTap: _rate,
                    child: Text(
                      'قيّم',
                      style: AppText.caption(t, size: 13).copyWith(
                        color: t.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _hero(Coach c) {
    Widget build({bool photoEditable = false}) =>
        ProfileHero(
          name: c.name,
          headline: c.headline,
          line: '${c.specialty.label} · ${c.area} · خبرة ${c.years} سنة',
          photo: _photo,
          cover: _cover,
          badge: c.verified ? verifiedTag() : null,
          // His rating, where the photo's line runs. No ratings, no stars: an
          // empty row of five would read as a zero, and a zero is a claim.
          rating: _heroRating(),
          onEditCover: _isOwner ? _editCover : null,
          // A closed switch simply means no mark: the provider is never told
          // that "management" has not enabled something on his own page.
          onEditPhoto: _isOwner && photoEditable ? _editPhoto : null,
          onEditText: null,
          // Each of the three is edited where it is written.
          onSaveName: _isOwner
              ? (String v) => widget.api.setProviderText(widget.coachId, name: v)
              : null,
          onSaveHeadline: _isOwner
              ? (String v) =>
                  widget.api.setProviderText(widget.coachId, headline: v)
              : null,
        );
    final Future<ProviderDashboard>? dash = _dash;
    if (dash == null) {
      return build();
    }
    return FutureBuilder<ProviderDashboard>(
      future: dash,
      builder: (BuildContext context, AsyncSnapshot<ProviderDashboard> s) {
        final ProviderDashboard? d = s.data;
        if (d == null) {
          return build();
        }
        return build(photoEditable: d.grantOn('photo'));
      },
    );
  }

  Future<void> _open(Coach c) async {
    // The profile is a guest's to read: the price, the specialty, the gym he
    // works from. Booking him is not.
    if (GuestScope.of(context)) {
      await askToRegister(
          context,
          action: c.specialty == CoachSpecialty.nutritionist
              ? 'تشترك مع أخصائي التغذية'
              : 'تشترك مع المدرب');
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) =>
            c.specialty == CoachSpecialty.nutritionist
                ? NutritionFollowUpScreen(
                    api: widget.api,
                    providerId: widget.coachId,
                  )
                : CommunityScreen(api: widget.api),
      ),
    );
  }

  String _priceLabel(Coach c) => c.specialty == CoachSpecialty.nutritionist
      ? '${egp(c.monthlyPrice)} / الشهر'
      : '${egp(c.pricePerSession)} / حصة';
}

/// The coach's before-and-after posts.
///
/// His words, his pictures, his name on them. The app writes none of it and
/// claims nothing about it. The star under a post is a like count open to any
/// member; it is deliberately one star and a number, never five stars, so it
/// cannot be read as his rating.
class _Posts extends StatefulWidget {
  const _Posts({required this.api, required this.coachId});

  final ApiClient api;
  final String coachId;

  @override
  State<_Posts> createState() => _PostsState();
}

class _PostsState extends State<_Posts> {
  late Future<List<CoachPost>> _posts = widget.api.coachPosts(widget.coachId);

  Future<void> _react(CoachPost post, String emoji) async {
    final CoachPost next = await widget.api.reactToPost(post.id, emoji);
    if (!mounted) {
      return;
    }
    setState(() {
      _posts = _posts.then((List<CoachPost> rows) => <CoachPost>[
            for (final CoachPost p in rows) p.id == next.id ? next : p,
          ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<CoachPost>>(
      future: _posts,
      builder: (BuildContext context, AsyncSnapshot<List<CoachPost>> snap) {
        final List<CoachPost> rows = snap.data ?? const <CoachPost>[];
        if (rows.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          children: <Widget>[
            for (final CoachPost post in rows)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.md,
                  AppSpace.lg,
                  0,
                ),
                child: SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(post.caption, style: AppText.body(t, size: 13)),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(child: _frame(t, post.beforeImage)),
                          const SizedBox(width: 8),
                          Expanded(child: _frame(t, post.afterImage)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Emoji only, no words: a word beside a picture is a
                      // claim the app makes about it, and the picture is his.
                      _ReactionRow(
                        post: post,
                        onPick: (String emoji) => _react(post, emoji),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Shows the empty slot until the picture's first frame is ready, then the
  /// picture. A slot that paints nothing while it waits reads as a hole in the
  /// card, which is worse than the empty state it replaces.
  ImageFrameBuilder _untilFirstFrame(AppTokens t, Widget empty) =>
      (BuildContext _, Widget child, int? frame, bool sync) =>
          frame == null && !sync ? empty : child;

  /// One of the two pictures on a post.
  ///
  /// With a picture, the picture. Without one, a quiet frame with a small mark
  /// in it: a flat grey rectangle reads as a broken image, not as an empty
  /// space, and the difference is the whole of what a member takes from it.
  Widget _frame(AppTokens t, String? image) {
    final Widget empty = DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: t.border),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.image_outlined, size: 20, color: t.textFaint),
            const SizedBox(height: 6),
            // A line that says what belongs here, so the slot reads as
            // something waiting to be filled rather than something broken.
            Text(
              'لسه مفيش صورة',
              key: const Key('post-image-empty'),
              style:
                  AppText.caption(t, size: 11).copyWith(color: t.textFaint),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
    return AspectRatio(
      aspectRatio: 1,
      child: image == null
          ? empty
          : ClipRRect(
              borderRadius: AppRadius.smAll,
              // A bundled picture (the demo seed's own) or a remote one. The
              // rule is the path: anything under assets/ ships with the app.
              // The picture and the empty slot are one widget with a branch,
              // and the branch has three states, not two: a picture that has
              // decoded, a picture that will not load, and a picture that has
              // not decoded yet. That third one used to paint nothing at all,
              // which is how a slot ends up as a blank block on a slow phone
              // and in every render. Until the first frame arrives, the slot
              // shows the empty state it would show if there were no picture.
              child: image.startsWith('assets/')
                  ? Image.asset(
                      image,
                      fit: BoxFit.cover,
                      frameBuilder: _untilFirstFrame(t, empty),
                      errorBuilder:
                          (BuildContext _, Object __, StackTrace? ___) => empty,
                    )
                  : Image.network(
                      image,
                      fit: BoxFit.cover,
                      frameBuilder: _untilFirstFrame(t, empty),
                      // A picture that will not load is the empty state, not an
                      // error the member has to read.
                      errorBuilder:
                          (BuildContext _, Object __, StackTrace? ___) => empty,
                    ),
            ),
    );
  }
}

/// The reactions on a post: the top two emoji and the total on the line, and
/// the five choices behind a long press.
///
/// One reaction per member, replaceable, and picking the same one again takes
/// it back. Nothing here is a score: there is no five-star row on a post,
/// because that is his rating and the two must never be read as the same thing.
class _ReactionRow extends StatelessWidget {
  const _ReactionRow({required this.post, required this.onPick});

  final CoachPost post;
  final ValueChanged<String> onPick;

  Future<void> _openPicker(BuildContext context) async {
    final AppTokens t = TokensScope.of(context);
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: t.surface,
      showDragHandle: true,
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
          child: Row(
            key: const Key('post-reaction-picker'),
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              for (final String emoji in CoachPost.choices)
                InkWell(
                  key: Key('post-reaction-${post.id}-$emoji'),
                  borderRadius: AppRadius.pillAll,
                  onTap: () => Navigator.of(sheet).pop(emoji),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(emoji, style: const TextStyle(fontSize: 30)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      onPick(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<String> top = post.topTwo;
    final String? mine = post.mine;
    return GestureDetector(
      key: Key('post-reactions-${post.id}'),
      // A long press opens the five, the way a reaction works everywhere.
      onLongPress: () => _openPicker(context),
      onTap: () => _openPicker(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final String emoji in top)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 3),
              child: Text(emoji, style: const TextStyle(fontSize: 15)),
            ),
          if (top.isEmpty)
            Text(
              'تفاعل',
              style: AppText.meta(t, size: 13).copyWith(color: t.textMuted),
            ),
          const SizedBox(width: 4),
          Text(
            '${post.total}',
            key: Key('post-reactions-count-${post.id}'),
            style: AppText.meta(t, size: 13),
          ),
          if (mine != null) ...<Widget>[
            const SizedBox(width: 6),
            Text(
              mine,
              key: Key('post-my-reaction-${post.id}'),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}

/// What members said, with no heading over it and nothing at all when nobody
/// has spoken: the stars under his name are the heading now, and a section
/// that says «no reviews yet» is a section that only ever prints a lack.
class _ReviewCards extends StatelessWidget {
  const _ReviewCards({required this.reviews, this.onSeeAll});

  final Future<List<CoachReview>> reviews;

  /// Opens the page with every review. The profile shows the first few.
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<CoachReview>>(
      future: reviews,
      builder: (BuildContext context, AsyncSnapshot<List<CoachReview>> snap) {
        final List<CoachReview> rows = snap.data ?? const <CoachReview>[];
        if (rows.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SizedBox(height: AppSpace.sm),
              for (final CoachReview r in rows.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  r.memberName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.label(t, size: 13),
                                ),
                              ),
                              // His own score, filled, so the stars under the
                              // average agree with it.
                              for (int i = 1; i <= 5; i++)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    start: 2,
                                  ),
                                  child: GymIcon(
                                    GymIcons.star,
                                    size: 13,
                                    color: i <= r.stars
                                        ? t.accent
                                        : t.borderStrong,
                                    filled: i <= r.stars,
                                  ),
                                ),
                            ],
                          ),
                          if (r.note.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(r.note, style: AppText.body(t, size: 12.5)),
                          ],
                        ],
                      ),
                    ),
                  ),
              if (rows.length > 4 && onSeeAll != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.sm),
                  child: GestureDetector(
                    key: const Key('coach-see-all-reviews'),
                    onTap: onSeeAll,
                    child: Text(
                      'شوف كل التقييمات (${rows.length})',
                      style: AppText.caption(t, size: 13).copyWith(
                        color: t.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Every review on its own page, reached from the profile.
class CoachReviewsScreen extends StatelessWidget {
  const CoachReviewsScreen(
      {super.key, required this.api, required this.coachId});

  final ApiClient api;
  final String coachId;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: Container(
        // The page itself is a gradient, not a flat fill: deepest at the bottom,
        // with a trace of emerald at the top so the hero sits on something.
        decoration: BoxDecoration(gradient: AppSurfaces.pageGradient(t)),
        child: SafeArea(
        child: Column(
          children: <Widget>[
            const ScreenHeader(title: 'التقييمات'),
            Expanded(
              child: FutureBuilder<List<CoachReview>>(
                future: api.coachReviews(coachId),
                builder: (BuildContext context,
                    AsyncSnapshot<List<CoachReview>> snap) {
                  final List<CoachReview> rows =
                      snap.data ?? const <CoachReview>[];
                  if (rows.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 0, AppSpace.lg, AppSpace.xl),
                    children: <Widget>[
                      for (final CoachReview r in rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.sm),
                          child: SurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        r.memberName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.label(t, size: 13),
                                      ),
                                    ),
                                    RatingStars(
                                        value: r.stars.toDouble(), size: 13),
                                  ],
                                ),
                                if (r.note.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(r.note,
                                      style: AppText.body(t, size: 12.5)),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

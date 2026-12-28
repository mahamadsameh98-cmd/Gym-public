import 'dart:typed_data';
import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/ads/ads_source.dart';
import '../../data/api_client.dart';
import '../../data/catalogue/member_catalogue.dart';
import '../../models/gym.dart';
import '../../models/member.dart';
import '../../models/visit.dart';
import '../../data/profile_photo.dart';
import '../../theme/app_theme.dart';
import '../../theme/motion.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/gym_identity.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/avatar.dart';
import '../nutrition/nutrition_dashboard_screen.dart';
import '../coaches/coaches_screen.dart';
import '../visits/rating_screen.dart';
import '../visits/visit_history_screen.dart';
import '../../util/greeting.dart';
import '../../data/recent_searches_store.dart';
import '../../data/recently_viewed_store.dart';
import '../../models/ad.dart';
import '../../models/coach.dart';
import '../gyms/gyms_screen.dart';
import '../nearby/map_screen.dart';
import '../nearby/nearby_screen.dart';


/// The customer home screen, ported from the HTML prototype.
///
/// Order on the page: location line, search field, filter chips, then the
/// member's own blocks (counts, last visit, membership, categories, training,
/// progress), then the offers and the gym list. Every block keeps its slot when
/// it has nothing to show, with a sentence saying why. The bottom navigation is
/// the scaffold's own bar.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({
    super.key,
    required this.api,
    required this.onOpenGym,
    required this.onOpenCoach,
    required this.onOpenAccount,
    this.adsSource,
    this.recentlyViewed,
    this.recentSearches,
  });

  final ApiClient api;

  /// Opens the gym profile for a gym id. The shell owns navigation, so the
  /// home screen only says which gym was tapped.
  final ValueChanged<String> onOpenGym;

  /// Opens a coach's or a nutritionist's profile. An ad belongs to whoever
  /// placed it, so a coach's card must not land on a gym page.
  final ValueChanged<String> onOpenCoach;

  /// Sends the member to the account tab, from the greeting avatar.
  final VoidCallback onOpenAccount;

  /// Handed in by a test that needs to push an ad at the screen; in the app it
  /// is null and the source comes from the data layer.
  final AdsSource? adsSource;

  /// Injected in tests; the screen keeps its own list on the device otherwise.
  final RecentlyViewedStore? recentlyViewed;

  /// The same, for what he searched for.
  final RecentSearchesStore? recentSearches;

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _search = TextEditingController();
  GymQuery _query = const GymQuery(favouriteIds: <String>{'elite-gym'});
  late final MemberCatalogue _catalogue =
      MemberCatalogue(api: widget.api);

  /// The feed with the gyms that actually exist merged into the nearby rows.
  /// An approved gym has to be findable from the screen the member opens
  /// first, not only from the full list.
  late Future<HomeFeed> _feed = _feedWithRealGyms(_query);

  /// The trainers worth showing on the home page, from the same list the
  /// coaches screen reads. Not invented, not a hand-picked demo row: the
  /// highest rated coaches the data actually has.
  /// The gyms he opened, most recent first. A way back, kept on the device.
  late final RecentlyViewedStore _recent = widget.recentlyViewed ??
      PrefsRecentlyViewedStore();
  late Future<List<String>> _recentIds = _recent.ids();

  /// What he searched for before, and whether the box has his attention.
  late final RecentSearchesStore _searches =
      widget.recentSearches ?? PrefsRecentSearchesStore();
  late Future<List<String>> _searchTerms = _searches.terms();
  final FocusNode _searchFocus = FocusNode();

  late final Future<List<Coach>> _trainers = widget.api
      .coaches(specialty: CoachSpecialty.coach)
      .then((List<Coach> rows) => (rows
        ..sort((Coach a, Coach b) => b.rating.compareTo(a.rating)))
          .take(6)
          .toList());
  int _bannerPage = 0;

  /// The header's slow drift: one full cycle every 30 seconds.
  ///
  /// Slow enough that he cannot watch it move, which is the point - it should
  /// never look frozen and never ask for attention. The ticker is muted by
  /// Flutter whenever this route is not on top, so a header nobody can see
  /// costs nothing.
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 30),
  )..repeat();

  /// How far the page has been scrolled, 0 to 1 over the header's own height.
  /// The header answers the scroll instead of performing on its own.
  final ValueNotifier<double> _scrolled = ValueNotifier<double>(0);
  static const double _headerDepth = 120;

  /// The offers carousel loops: a long virtual page list, opened in the middle
  /// so a swipe works in both directions from the start. The offer is picked
  /// with a modulo, so the third is followed by the first and swiping back from
  /// the first lands on the third.
  PageController? _offersPage;
  static const int _offerLoops = 1000;

  PageController _offerController(int count) =>
      _offersPage ??= PageController(initialPage: count * (_offerLoops ~/ 2));
  int _offerPage = 0;

  @override
  void dispose() {
    _drift.dispose();
    _scrolled.dispose();
    _search.dispose();
    _searchFocus.dispose();
    _offersPage?.dispose();
    _bannerTimer?.cancel();
    _bannersPage?.dispose();
    super.dispose();
  }

  Future<HomeFeed> _feedWithRealGyms(GymQuery query) async {
    final HomeFeed base = await widget.api.homeFeed(query: query);
    final List<Gym> merged = await _catalogue.mergeInto(base.gyms, query: query);
    if (merged.length == base.gyms.length) {
      return base;
    }
    // A gym we can place counts towards the nearby figure; one we cannot is
    // not silently added to a number the member reads as "near me".
    final Set<String> before = base.gyms.map((Gym g) => g.id).toSet();
    final int added = merged
        .where((Gym g) => !before.contains(g.id) && g.distanceKm > 0)
        .length;
    return base.withGyms(merged, nearbyCount: base.nearbyCount + added);
  }

  void _reload() {
    setState(() {
      _feed = _feedWithRealGyms(_query);
    });
  }

  void _setQuery(GymQuery next) {
    _query = next;
    _reload();
  }

  void _toggleFavourite(String gymId) {
    final Set<String> next = <String>{..._query.favouriteIds};
    if (!next.remove(gymId)) {
      next.add(gymId);
    }
    _setQuery(_query.copyWith(favouriteIds: next));
  }

  /// Where the paid cards come from: the admin's documents when the app is
  /// talking to the database, the demo record otherwise. A stream, so an ad
  /// the admin writes appears here without the member reopening the app.
  late final AdsSource _adSource = widget.adsSource ?? AdsSource.forApp(widget.api);

  /// One subscription for the screen's life. Reading the source inside build
  /// would resubscribe on every rebuild, and a pushed change would never
  /// arrive because the old stream was thrown away.
  late final Stream<List<SponsoredAd>> _adStream = _adSource.watch();

  /// The pop-up is offered once per open, from the first list that arrives.
  bool _popupChecked = false;

  /// The pop-up placement: one ad, once per member per day. A card that
  /// interrupts him is worth exactly one interruption, so the day key makes
  /// every later open of the same day quiet.
  ///
  /// It reads the list the slot already has rather than listening to the ads
  /// stream a second time: the screen holds one subscription, and a second
  /// listener would fight it.
  void _maybeShowPopupAd(List<SponsoredAd> all) {
    if (!mounted) {
      return;
    }
    final DateTime now = DateTime.now();
    final List<SponsoredAd> popups = all
        .where((SponsoredAd a) => a.placement == AdPlacement.popup)
        .where((SponsoredAd a) => a.showTo(now: now))
        .toList();
    if (popups.isEmpty) {
      return;
    }
    final SponsoredAd ad = popups.first;
    final String day = '${now.year}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    SharedPreferences.getInstance().then((SharedPreferences prefs) {
      final String key = 'gymreach.adpopup.${ad.id}';
      if (prefs.getString(key) == day || !mounted) {
        return;
      }
      prefs.setString(key, day);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        final AppTokens tokens = TokensScope.of(context);
        showModalBottomSheet<void>(
          context: context,
          backgroundColor: tokens.surface,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadius.card),
            ),
          ),
          builder: (BuildContext sheet) => SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text('إعلان',
                              style: AppText.meta(tokens, size: 12)),
                        ),
                        GestureDetector(
                          key: const Key('ad-popup-close'),
                          onTap: () => Navigator.of(sheet).pop(),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(Icons.close,
                                size: 18, color: tokens.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AdSlot(
                    key: const Key('ad-slot-popup'),
                    ads: <SponsoredAd>[ad],
                    demo: widget.api.isDemoData,
                    onShown: _adSource.recordImpression,
                    onTapped: _adSource.recordTap,
                    onOpenGym: (String id) {
                      Navigator.of(sheet).pop();
                      widget.onOpenGym(id);
                    },
                    onOpenCoach: (String id) {
                      Navigator.of(sheet).pop();
                      widget.onOpenCoach(id);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      });
    });
  }


  /// The banner carousel: the platform's own paid placements. It advances on
  /// its own while nobody is touching it, and stops while a thumb is on it,
  /// because a card that slides away under the finger cannot be read or tapped.
  /// One banner means no rotation and no dots.
  Timer? _bannerTimer;
  PageController? _bannersPage;
  bool _bannerHeld = false;

  PageController _bannerController() => _bannersPage ??= PageController();

  void _startBannerRotation(int count) {
    _bannerTimer?.cancel();
    if (count < 2) {
      return;
    }
    _bannerTimer = Timer.periodic(const Duration(seconds: 5), (Timer timer) {
      if (_bannerHeld || !mounted) {
        return;
      }
      final PageController? page = _bannersPage;
      if (page == null || !page.hasClients) {
        return;
      }
      page.animateToPage(
        (_bannerPage + 1) % count,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _holdBanner() {
    _bannerHeld = true;
    _bannerTimer?.cancel();
  }

  void _releaseBanner(int count) {
    _bannerHeld = false;
    _startBannerRotation(count);
  }


  /// True while the member is typing a search: the page collapses to results.
  bool get _searching => _query.search.trim().isNotEmpty;

  /// Where he is, typed by him and kept on his own record.
  Future<void> _editArea(HomeFeed feed) async {
    final TextEditingController area = TextEditingController(
      text: feed.areaLabel,
    );
    final TextEditingController city = TextEditingController(
      text: feed.cityLabel,
    );
    final bool? save = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheet) {
        final AppTokens t = TokensScope.of(sheet);
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheet).viewInsets.bottom,
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.lg,
              AppSpace.xl,
              AppSpace.xl,
            ),
            decoration: BoxDecoration(
              color: t.background,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.card),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('منطقتك', style: AppText.title(t)),
                const SizedBox(height: 4),
                Text(
                  'المنطقة اللي بتتمرن فيها، عشان نوريك الجيمات القريبة منك.',
                  style: AppText.caption(t, size: 13),
                ),
                const SizedBox(height: AppSpace.lg),
                AppTextField(
                  controller: area,
                  label: 'المنطقة',
                  hint: 'التجمع الخامس',
                ),
                const SizedBox(height: AppSpace.md),
                AppTextField(
                  controller: city,
                  label: 'المدينة',
                  hint: 'القاهرة',
                ),
                const SizedBox(height: AppSpace.lg),
                AppButton(
                  label: 'احفظ',
                  onPressed: () => Navigator.of(sheet).pop(true),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (save != true) {
      return;
    }
    await widget.api.setMemberArea(
      city: city.text,
      area: area.text,
    );
    if (mounted) {
      _reload();
    }
  }

  void _soon(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label جاية في المرحلة الجاية')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<HomeFeed>(
          future: _feed,
          builder: (BuildContext context, AsyncSnapshot<HomeFeed> snap) {
            final HomeFeed? feed = snap.data;
            if (feed == null) {
              if (snap.hasError) {
                return _ErrorView(tokens: t, onRetry: _reload);
              }
              // The page's own shape, standing in for the page: the screen
              // does not jump when the data lands, and a slow connection looks
              // like loading rather than like a stall.
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.xxl),
                children: <Widget>[
                  const Skeleton(height: 132, radius: AppRadius.card),
                  const SizedBox(height: AppSpace.lg),
                  const Skeleton(height: 18, width: 120),
                  const SizedBox(height: AppSpace.md),
                  const Skeleton(height: 96, radius: AppRadius.card),
                  const SizedBox(height: AppSpace.md),
                  const Skeleton(height: 96, radius: AppRadius.card),
                  const SizedBox(height: AppSpace.lg),
                  const Skeleton(height: 18, width: 160),
                  const SizedBox(height: AppSpace.md),
                  const Skeleton(height: 96, radius: AppRadius.card),
                ],
              );
            }
            return NotificationListener<ScrollNotification>(
              onNotification: (ScrollNotification n) {
                final double depth =
                    (n.metrics.pixels / _headerDepth).clamp(0.0, 1.0);
                if ((depth - _scrolled.value).abs() > 0.01) {
                  _scrolled.value = depth;
                }
                return false;
              },
              child: ListView(
                padding: EdgeInsets.zero,
                children: <Widget>[
                  _buildHero(t, feed),
                  // What he searched for before, while the box has his
                  // attention and is still empty. It goes away the moment he
                  // types, so it never sits between him and his results.
                  if (_searchFocus.hasFocus && _search.text.isEmpty)
                    _buildRecentSearches(t),
                  if (!_searching) _adSlot(t, AdPlacement.top),
                  if (_searching) ...<Widget>[
                    _buildSectionHeader(
                      t,
                      'نتايج البحث',
                      'امسح',
                      meta: countLabel(
                          feed.gyms.length + feed.searchCoaches.length,
                          'نتايج',
                          'نتيجة',
                          'نتيجتين'),
                      onAction: _clearSearch,
                    ),
                    // People first: a member who types a trainer's name is
                    // looking for a person, not a gym that happens to share a
                    // word with it.
                    ...feed.searchCoaches.toList().asMap().entries.map(
                          (MapEntry<int, Coach> e) => StaggeredIn(
                            index: e.key,
                            child: _buildPersonResult(t, e.value),
                          ),
                        ),
                    if (feed.gyms.isEmpty && feed.searchCoaches.isEmpty)
                      _emptyGyms(t, searching: true)
                    else
                      ...feed.gyms.toList().asMap().entries.map(
                            (MapEntry<int, Gym> e) => StaggeredIn(
                              index: e.key + feed.searchCoaches.length,
                              child: _buildGymCard(t, e.value),
                            ),
                          ),
                  ] else ...<Widget>[
                    // The page reads top to bottom as: what the platform is
                    // showing him, what he can go and find, and then the gyms.
                    // His own numbers are not here: visits live in «تقدّمي»
                    // and whether he has a membership is on his card, so a
                    // second place saying either of those is noise.
                    _buildCategoryTiles(t),
                    _buildSectionHeader(
                      t,
                      'عروض ليك',
                      'الكل',
                      meta: countLabel(
                          feed.offers.length, 'عروض', 'عرض', 'عرضين'),
                    ),
                    _buildOffersRow(t, feed.offers),
                    if (!_searching) _adSlot(t, AdPlacement.middle),
                    _buildTrainersSection(t),
                    _buildRecentlyViewed(t, feed),
                    _buildSectionHeader(
                      t,
                      'استكشف الجيمات',
                      'الكل',
                      meta:
                          countLabel(feed.gyms.length, 'جيمات', 'جيم', 'جيمين'),
                      onAction: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) =>
                              GymsScreen(api: widget.api),
                        ),
                      ),
                    ),
                    if (feed.gyms.isEmpty)
                      _emptyGyms(t, searching: false)
                    else
                      ...feed.gyms.map((Gym g) => _buildGymCard(t, g)),
                    if (!_searching) _adSlot(t, AdPlacement.end),
                    _buildBanner(t, feed.banners),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHero(AppTokens t, HomeFeed feed) {
    final ProfilePhoto? photo = PhotoScope.maybeOf(context);
    final Member member = feed.member;
    final String greeting = Greeting.now();
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            MemberAvatar(
              name: member.name,
              photo: photo?.bytes,
              size: 48,
              onTap: widget.onOpenAccount,
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    greeting,
                    style: AppText.caption(t, size: 13).copyWith(
                      color: t.onBannerMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    member.firstName,
                    style: AppText.h2(t, size: 21).copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            // No bell and no gear here. Both led to a screen «حسابي» already
            // has: the notices list, and the appearance row that is the only
            // thing the gear's sheet held. A second door to the same room is
            // what the owner asked to stop.
          ],
        ),
        const SizedBox(height: AppSpace.xl),
        // His area, not the app's. It is empty until he types one, and the
        // line then asks him for it instead of printing a neighbourhood he
        // never chose. Tapping it is how he sets or changes it.
        InkWell(
          onTap: () => _editArea(feed),
          child: Row(
            children: <Widget>[
              GymIcon(GymIcons.pin, size: 15, color: t.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      TextSpan(
                        text: feed.areaLabel.trim().isEmpty
                            ? 'حدد منطقتك'
                            : 'أنت في ',
                      ),
                      if (feed.areaLabel.trim().isNotEmpty)
                        TextSpan(
                          text: feed.cityLabel.trim().isEmpty
                              ? feed.areaLabel
                              : '${feed.areaLabel}، ${feed.cityLabel}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                  style: AppText.caption(t, size: 13).copyWith(
                    color: t.onBannerMuted,
                  ),
                ),
              ),
              GymIcon(
                GymIcons.chevron,
                size: 13,
                color: t.onBannerMuted,
                flip: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Row(
          children: <Widget>[
            Expanded(
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.lg,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: AppRadius.buttonAll,
                  border: Border.all(color: t.glassBorder),
                ),
                child: Row(
                  children: <Widget>[
                    GymIcon(GymIcons.search, size: 19, color: t.onBannerMuted),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        focusNode: _searchFocus,
                        onTap: () => setState(() {}),
                        onSubmitted: _rememberSearch,
                        onChanged: (String value) =>
                            _setQuery(_query.copyWith(search: value)),
                        style: AppText.body(t, size: 14).copyWith(
                          color: Colors.white,
                        ),
                        cursorColor: t.accent,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          hintText: 'دور على جيم أو خطة',
                          hintStyle: AppText.body(t, size: 14).copyWith(
                            color: t.onBannerMuted,
                          ),
                          // Clearing from the field itself: the results header
                          // has its own «امسح», but the moment a member wants
                          // it is while he is typing, not after he has
                          // scrolled down to the results.
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : Semantics(
                                  button: true,
                                  label: 'مسح البحث',
                                  child: GestureDetector(
                                    key: const Key('search-clear'),
                                    onTap: _clearSearch,
                                    behavior: HitTestBehavior.opaque,
                                    child: Icon(
                                      Icons.close,
                                      size: 17,
                                      color: t.onBannerMuted,
                                    ),
                                  ),
                                ),
                          suffixIconConstraints: const BoxConstraints(
                            minWidth: 30,
                            minHeight: 30,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            _heroButton(
              t,
              GymIcons.filter,
              () => _openFilterSheet(t),
              key: const Key('home-filter'),
              badge: _query.activeCount,
              size: 50,
              radius: AppRadius.button,
            ),
          ],
        ),
        const SizedBox(height: AppSpace.md),
        _buildFilterChips(t, onHero: true, nearbyCount: feed.nearbyCount),
      ],
    );
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_drift, _scrolled]),
      // The children are built once and handed in, so the drift and the scroll
      // repaint the header's own paint, not the greeting, the search field or
      // the chips inside it.
      child: content,
      builder: (BuildContext context, Widget? child) {
        final double phase = _drift.value * 2 * 3.14159265;
        final double deep = _scrolled.value;
        // The gradient's direction turns a full turn every 30 seconds: at any
        // moment it is a still picture, over time it is never the same one.
        final Alignment begin = Alignment(
          -1 + 0.35 * math.sin(phase),
          -1 + 0.15 * math.cos(phase),
        );
        final Alignment end = Alignment(
          1 - 0.35 * math.sin(phase),
          1 - 0.15 * math.cos(phase),
        );
        // The one thing in the header that moves. A single soft glow drifts
        // across the surface under the text, at a low alpha: it reads as the
        // surface breathing rather than as an animation asking for attention,
        // and it is painted under the greeting so nothing over it changes
        // contrast or position.
        final Alignment glow = Alignment(
          0.9 * math.sin(phase),
          0.6 * math.cos(phase),
        );
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: begin,
              end: end,
              colors: t.heroGradient,
            ),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.lg),
            ),
          ),
          // Scrolling deepens the block and takes a little of its height back:
          // the header answers him instead of moving on its own.
          foregroundDecoration: BoxDecoration(
            color: const Color(0xFF101C2C).withValues(alpha: 0.28 * deep),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.lg),
            ),
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(AppRadius.lg),
                      ),
                      gradient: RadialGradient(
                        center: glow,
                        radius: 0.85,
                        colors: <Color>[
                          const Color(0xFFFFFFFF).withValues(alpha: 0.16),
                          const Color(0xFFFFFFFF).withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.xl,
                  AppSpace.lg - 6 * deep,
                  AppSpace.xl,
                  AppSpace.xl - 10 * deep,
                ),
                child: child,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroButton(
    AppTokens t,
    GymIconData icon,
    VoidCallback onTap, {
    int badge = 0,
    double size = 44,
    double radius = AppRadius.pill,
    Key? key,
  }) {
    return Material(
      key: key,
      color: Colors.white.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              GymIcon(icon, size: 20, color: Colors.white),
              if (badge > 0)
                Positioned(
                  top: 8,
                  right: 9,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: t.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The two things he does to the list under it: narrow it to what he saved,
  /// or open the gyms near him. Both are controls, not figures: the count is
  /// the real number of registered gyms near him and tapping it opens them.
  /// A trainer or a nutritionist in the search results, with its own kind on
  /// the row and a tap that opens that person.
  Widget _buildPersonResult(AppTokens t, Coach c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        key: Key('search-person-${c.id}'),
        onTap: () => widget.onOpenCoach(c.id),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(c.name, style: AppText.title(t, size: 15)),
                  const SizedBox(height: 3),
                  Text(
                    c.area.isEmpty
                        ? c.specialty.label
                        : '${c.specialty.label} · ${c.area}',
                    style: AppText.caption(t, size: 13),
                  ),
                  if (c.headline.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(c.headline, style: AppText.body(t, size: 12.5)),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_left, size: 18, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips(AppTokens t,
      {bool onHero = false, int nearbyCount = 0}) {
    final int active = _query.activeCount;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          // No «فلتر» chip here: the button beside the search field opens the
          // same sheet and already carries the count, and the row has to fit
          // three chips on a 360 phone without clipping one of them.
          _chip(
            t,
            label: 'الخريطة',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext _) => MapScreen(api: widget.api),
              ),
            ),
          ),
          _chip(
            t,
            onHero: onHero,
            // His own set, counted over every gym we can measure for him, so
            // tapping another chip cannot move this number.
            // The screen's own name, short enough to fit beside the other two
            // at 360 without clipping the last chip.
            label: nearbyCount == 0
                ? 'قريب منك'
                : 'قريب منك · $nearbyCount',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext _) => NearbyScreen(api: widget.api),
              ),
            ),
          ),
          _chip(
            t,
            label: _query.favouriteIds.isEmpty
                ? 'المفضلة'
                : 'المفضلة · ${countLabel(_query.favouriteIds.length, 'جيمات', 'جيم', 'جيمين')}',
            on: _query.favouritesOnly,
            onTap: () => _setQuery(
              _query.copyWith(favouritesOnly: !_query.favouritesOnly),
            ),
          ),
          if (_query.trainerOnly)
            _chip(
              t,
              label: 'مع مدرب ✕',
              on: true,
              onTap: () => _setQuery(_query.copyWith(trainerOnly: false)),
            ),
          if (_query.womenOnly)
            _chip(
              t,
              label: 'نسائي فقط ✕',
              on: true,
              onTap: () => _setQuery(_query.copyWith(womenOnly: false)),
            ),
          if (_query.openNowOnly)
            _chip(
              t,
              label: 'فاتح دلوقتي ✕',
              on: true,
              onTap: () => _setQuery(_query.copyWith(openNowOnly: false)),
            ),
          if (_query.maxMonthPrice != null)
            _chip(
              t,
              label: 'لحد ${_query.maxMonthPrice} ج.م ✕',
              on: true,
              onTap: () => _setQuery(_query.copyWith(clearMaxPrice: true)),
            ),
          if (_query.maxKm != null)
            _chip(
              t,
              label: '${_query.maxKm!.toStringAsFixed(0)} كم ✕',
              on: true,
              onTap: () => _setQuery(_query.copyWith(clearMaxKm: true)),
            ),
          if (_query.minRating != null)
            _chip(
              t,
              label: '${_query.minRating}+ ✕',
              on: true,
              onTap: () => _setQuery(_query.copyWith(clearMinRating: true)),
            ),
        ],
      ),
    );
  }

  Widget _chip(
    AppTokens t, {
    required String label,
    bool on = false,
    GymIconData? icon,
    VoidCallback? onTap,
    bool onHero = false,
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: on
                ? t.action
                : (onHero ? Colors.white.withValues(alpha: 0.10) : t.surface),
            borderRadius: AppRadius.pillAll,
            border: Border.all(
              color:
                  on ? Colors.transparent : (onHero ? t.glassBorder : t.border),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                GymIcon(
                  icon,
                  size: 14,
                  color:
                      on ? t.onAction : (onHero ? Colors.white : t.textMuted),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppText.caption(t, size: 13).copyWith(
                  fontWeight: FontWeight.w600,
                  color: on ? t.onAction : (onHero ? Colors.white : t.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The visit slot: the last visit and its rating, or a sentence saying there
  /// is nothing yet. It never disappears, so the page keeps its shape.
  /// The membership slot: renew when it is close, show where it stands when it
  /// is fine, and say there is none when there is none.
  /// The name of the gym a subscription is at, from the gyms this feed carries.
  Widget _emptyGyms(AppTokens t, {required bool searching}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            searching
                ? 'لا توجد صالات بهذا الاسم. البحث بكلمة أقصر أو باسم المنطقة '
                    'يعطي نتائج أكثر.'
                : 'لا توجد صالات مطابقة لهذا الفلتر.',
            style: AppText.meta(t),
          ),
          // A state with nothing in it still owes the member a next step.
          const SizedBox(height: 10),
          AppButton(
            label: searching ? 'امسح البحث' : 'امسح الفلتر',
            tone: AppButtonTone.outline,
            expand: false,
            height: 44,
            arrow: false,
            onPressed: searching ? _clearSearch : _clearFilters,
          ),
        ],
      ),
    );
  }

  Widget _buildNoticeStrip(
    AppTokens t, {
    required String text,
    required String sub,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  text,
                  style: TextStyle(
                    color: t.stripText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(sub, style: AppText.meta(t, size: 13)),
              ],
            ),
          ),
          if (actionLabel != null) ...<Widget>[
            const SizedBox(width: 10),
            InkWell(
              borderRadius: AppRadius.buttonAll,
              onTap: onAction,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: t.action,
                  borderRadius: AppRadius.buttonAll,
                ),
                child: Text(
                  actionLabel,
                  style:
                      AppText.button(t, size: 12).copyWith(color: t.onAction),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// One door into the training screens. The home tab stays about finding gyms
  /// and plans, so this is a single quiet strip, not a dashboard.
  /// The searches he made before, as chips he can run again.
  Widget _buildRecentSearches(AppTokens t) {
    return FutureBuilder<List<String>>(
      future: _searchTerms,
      builder: (BuildContext context, AsyncSnapshot<List<String>> snap) {
        final List<String> terms = snap.data ?? const <String>[];
        if (terms.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md,
              AppSpace.lg, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text('آخر ما دورت عليه',
                        style: AppText.meta(t, size: 12)),
                  ),
                  GestureDetector(
                    key: const Key('recent-searches-clear'),
                    onTap: () {
                      _searches.forget();
                      setState(() => _searchTerms = _searches.terms());
                    },
                    child: Text('امسح',
                        style: AppText.caption(t, size: 12)
                            .copyWith(color: t.action)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final String term in terms)
                    GestureDetector(
                      key: Key('recent-search-$term'),
                      onTap: () {
                        _search.text = term;
                        _setQuery(_query.copyWith(search: term));
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: AppRadius.pillAll,
                          border: Border.all(color: t.border),
                        ),
                        child: Text(term,
                            style: AppText.caption(t, size: 12)
                                .copyWith(color: t.text)),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Records what he searched for, once he has actually searched: a submit,
  /// not every keystroke, or the list fills with prefixes of one word.
  void _rememberSearch(String value) {
    final String clean = value.trim();
    if (clean.isEmpty) {
      return;
    }
    _searches.remember(clean);
    setState(() => _searchTerms = _searches.terms());
  }

  void _clearSearch() {
    _search.clear();
    _setQuery(_query.copyWith(search: ''));
  }

  /// Every narrowing filter back to nothing, so an empty result has a way out
  /// that does not mean hunting for the chips that caused it.
  void _clearFilters() {
    _setQuery(GymQuery(favouriteIds: _query.favouriteIds));
  }

  /// Opens the rating screen for the newest visit that has no rating yet, and
  /// falls back to the visit history when everything is already rated.
  Future<void> _openRating() async {
    final Member member = await widget.api.currentMember();
    final List<Visit> visits = await widget.api.visits(member.id);
    if (!mounted) {
      return;
    }
    Visit? next;
    for (final Visit v in visits) {
      if (!v.rated) {
        next = v;
        break;
      }
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => next == null
            ? VisitHistoryScreen(api: widget.api)
            : RatingScreen(api: widget.api, visit: next),
      ),
    );
  }

  Widget _buildCategoryTiles(AppTokens t) {
    // Four doors, in his order: the gyms, his calories on its own, the two
    // specialists together, and the supplements. The calorie door is
    // «سعراتي» because «تغذية» beside «تغذية وتدريب» read as two names for
    // the same thing.
    const List<String> labels = <String>[
      'جيم',
      'سعراتي',
      'تغذية وتدريب',
      'مكملات',
    ];
    const List<GymIconData> icons = <GymIconData>[
      GymIcons.dumbbell,
      GymIcons.nutrition,
      GymIcons.person,
      GymIcons.capsule,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: List<Widget>.generate(labels.length, (int i) {
          const bool selected = false;
          return Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: i == labels.length - 1 ? 0 : 10,
              ),
              child: InkWell(
                onTap: () {
                  switch (i) {
                    case 0:
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) =>
                              GymsScreen(api: widget.api),
                        ),
                      );
                    case 1:
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) =>
                              NutritionDashboardScreen(api: widget.api),
                        ),
                      );
                    case 2:
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) =>
                              CoachesScreen(api: widget.api),
                        ),
                      );
                    default:
                      _soon('قسم ${labels[i]}');
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                  decoration: BoxDecoration(
                    color: selected ? t.actionSoft : t.card,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(
                      color: selected ? t.action : t.border,
                      width: selected ? 1.4 : 1,
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      GymIcon(
                        icons[i],
                        size: 26,
                        color: selected ? t.action : _labelEmerald(t),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        labels[i],
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          color: t.text,
                          fontSize: 12.5,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      // Said where it is true: this tile opens nothing yet.
                      if (i == 3)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            'قريباً',
                            style: AppText.caption(t, size: 13).copyWith(
                              color: t.textMuted,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBanner(AppTokens t, List<PromoBanner> banners) {
    if (banners.isEmpty) {
      return const SizedBox.shrink();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _bannerTimer == null && banners.length > 1) {
        _startBannerRotation(banners.length);
      }
    });
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          height: 176,
          margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Listener(
            onPointerDown: (_) => _holdBanner(),
            onPointerUp: (_) => _releaseBanner(banners.length),
            onPointerCancel: (_) => _releaseBanner(banners.length),
            child: PageView.builder(
            controller: _bannerController(),
            itemCount: banners.length,
            // Only when it really changed: a setState during the first layout
            // of this carousel can rebuild it inside the same frame, and that
            // frame never finishes.
            onPageChanged: (int page) {
              if (page != _bannerPage) {
                setState(() => _bannerPage = page);
              }
            },
            itemBuilder: (BuildContext context, int index) {
              final PromoBanner b = banners[index];
              return Container(
                decoration: BoxDecoration(
                  borderRadius: AppRadius.cardAll,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: t.bannerGradient,
                  ),
                  border: Border.all(color: t.bannerBorder),
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(b.kicker,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.overline(t, size: 12)
                            .copyWith(color: t.accent)),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(b.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.title(t, size: 20)
                                  .copyWith(color: t.onBanner, height: 1.12)),
                          const SizedBox(height: 4),
                          Flexible(
                              child: Text(b.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.meta(t, size: 13)
                                      .copyWith(color: t.onBannerMuted))),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: AppButton(
                        label: b.cta,
                        expand: false,
                        height: 40,
                        tone: AppButtonTone.outline,
                        onPressed: () => b.opensProfile
                            ? widget.onOpenCoach(b.ownerId)
                            : widget.onOpenGym(b.ownerId),
                      ),
                    ),
                  ],
                ),
              );
            },
            ),
          ),
        ),
        if (banners.length > 1) _buildDots(t, banners.length),
      ],
    );
  }

  Widget _buildDots(AppTokens t, int count) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List<Widget>.generate(count, (int i) {
          final bool active = i == _bannerPage;
          return Container(
            width: active ? 18 : 6,
            height: 6,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: active ? t.action : t.border,
              borderRadius: AppRadius.pillAll,
            ),
          );
        }),
      ),
    );
  }

  Widget _buildSectionHeader(
    AppTokens t,
    String title,
    String action, {
    String? meta,
    VoidCallback? onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: AppText.title(t)),
                if (meta != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(meta, style: AppText.meta(t, size: 13)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: AppRadius.pillAll,
            onTap: onAction ?? () => _soon(title),
            child: Text(action,
                style: AppText.label(t, size: 14)
                    .copyWith(color: _labelEmerald(t))),
          ),
        ],
      ),
    );
  }

  /// The emerald that reads on this mode: the lighter tint on dark, the true
  /// emerald on ivory.
  Color _labelEmerald(AppTokens t) =>
      t.isDark ? const Color(0xFF6FD3A8) : t.action;

  /// The paid slot: one card, labelled as an ad, above the offers. A gym pays
  /// the platform for the placement; the member is told it is an ad, because a
  /// card that looks like an offer from us and is not one is a lie.
  /// One placement's slot. Every live ad that targets this member and has
  /// budget left renders here, rotating on its own duration; one ad means no
  /// rotation and no dots.
  Widget _adSlot(AppTokens t, AdPlacement placement) {
    return StreamBuilder<List<SponsoredAd>>(
      stream: _adStream,
      builder: (BuildContext context, AsyncSnapshot<List<SponsoredAd>> snap) {
        final List<SponsoredAd>? all = snap.data;
        if (all == null || all.isEmpty) {
          return const SizedBox.shrink();
        }
        if (!_popupChecked) {
          _popupChecked = true;
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _maybeShowPopupAd(all));
        }
        final DateTime now = DateTime.now();
        final List<SponsoredAd> live = all
            .where((SponsoredAd a) => a.placement == placement)
            // The audience is checked with what we know about him. Fields we
            // do not know do not exclude him, so nobody is hidden by a gap in
            // our own record.
            .where((SponsoredAd a) => a.showTo(now: now))
            .toList();
        if (live.isEmpty) {
          return const SizedBox.shrink();
        }
        return AdSlot(
          key: Key('ad-slot-${placement.name}'),
          ads: live,
          demo: widget.api.isDemoData,
          onShown: _adSource.recordImpression,
          onTapped: _adSource.recordTap,
          onOpenGym: widget.onOpenGym,
          onOpenCoach: widget.onOpenCoach,
        );
      },
    );
  }

  Widget _buildOffersRow(AppTokens t, List<Offer> offers) {
    if (offers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Text(
          'مفيش عروض في منطقتك دلوقتي. العروض بتظهر هنا أول ما تنزل.',
          style: AppText.meta(t),
        ),
      );
    }
    // One offer per card, one card per swipe: a page is a page, not a third of
    // the screen with two neighbours peeking in.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          height: 156,
          child: PageView.builder(
            controller: _offerController(offers.length),
            padEnds: false,
            onPageChanged: (int page) {
              final int next = page % offers.length;
              if (next != _offerPage) {
                setState(() => _offerPage = next);
              }
            },
            itemCount: offers.length * _offerLoops,
            itemBuilder: (BuildContext context, int index) {
              final Offer o = offers[index % offers.length];
              return Padding(
                padding: const EdgeInsetsDirectional.only(start: 16, end: 16),
                child: InkWell(
                  borderRadius: AppRadius.cardAll,
                  onTap: () => o.opensProfile
                      ? widget.onOpenCoach(o.ownerId)
                      : widget.onOpenGym(o.ownerId),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: AppRadius.cardAll,
                      border: Border.all(color: t.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: t.accent,
                                borderRadius: AppRadius.pillAll,
                              ),
                              child: Text(
                                o.badge,
                                style: AppText.caption(t, size: 13).copyWith(
                                  color: t.onAccent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Spacer(),
                            // No icon here any more. It was a pin with no
                            // value beside it, and an offer carries no
                            // location of its own: an icon that points at
                            // nothing is the same fault as a number nothing
                            // computed.
                            if (o.opensProfile)
                              GymIcon(
                                GymIcons.person,
                                size: 15,
                                color: t.textMuted,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.md),
                        Text(
                          o.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          o.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.meta(t, size: 13),
                        ),
                        const Spacer(),
                        Row(
                          children: <Widget>[
                            Text(
                              o.opensProfile ? 'شوف المدرب' : 'شوف العرض',
                              style: AppText.caption(t, size: 13).copyWith(
                                // Token emerald: the lighter green here was
                                // from before the palette was settled.
                                color: t.action,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 2),
                            GymIcon(
                              GymIcons.arrow,
                              size: 13,
                              // Emerald from the tokens, not the older
                              // lighter green that was here before the palette
                              // was settled.
                              color: t.action,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List<Widget>.generate(offers.length, (int i) {
              final bool active = i == _offerPage;
              // Round dots, not bars: the active one is a wider dot, the rest
              // are small and muted, and there are only as many as pages.
              return AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: active ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? t.action : t.border,
                  borderRadius: AppRadius.pillAll,
                ),
                margin: const EdgeInsets.symmetric(horizontal: 3),
              );
            }),
          ),
        ),
      ],
    );
  }

  /// The gyms he opened, most recent first.
  ///
  /// Only gyms that are in the feed he is looking at: an id whose gym he can no
  /// longer see is dropped rather than rendered as a blank card, and the row is
  /// absent when there is nothing to go back to.
  Widget _buildRecentlyViewed(AppTokens t, HomeFeed feed) {
    return FutureBuilder<List<String>>(
      future: _recentIds,
      builder: (BuildContext context, AsyncSnapshot<List<String>> snap) {
        final List<String> ids = snap.data ?? const <String>[];
        final Map<String, Gym> byId = <String, Gym>{
          for (final Gym g in feed.gyms) g.id: g,
        };
        final List<Gym> rows = <Gym>[
          for (final String id in ids)
            if (byId[id] != null) byId[id]!,
        ].take(6).toList();
        if (rows.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildSectionHeader(t, 'شوفتها قريب', ''),
            SizedBox(
              height: 84,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: rows.length,
                separatorBuilder: (BuildContext _, int __) =>
                    const SizedBox(width: 10),
                itemBuilder: (BuildContext context, int i) => SizedBox(
                  width: 150,
                  child: SurfaceCard(
                    onTap: () => _openGym(rows[i].id),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 40,
                          height: 40,
                          child: _GymCover(
                            gym: rows[i],
                            api: widget.api,
                            tokens: t,
                            size: 40,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            rows[i].name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.label(t, size: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The coaches worth showing, under the offers.
  ///
  /// The row disappears when there is nobody to show rather than standing
  /// empty with a heading: a section that says "no trainers" on a home page
  /// reads as an app that has none.
  Widget _buildTrainersSection(AppTokens t) {
    return FutureBuilder<List<Coach>>(
      future: _trainers,
      builder: (BuildContext context, AsyncSnapshot<List<Coach>> snap) {
        final List<Coach> rows = snap.data ?? const <Coach>[];
        if (rows.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _buildSectionHeader(
              t,
              'مدربين',
              'الكل',
              meta: countLabel(rows.length, 'مدربين', 'مدرب', 'مدربين'),
            ),
            SizedBox(
              height: 176,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: rows.length,
                separatorBuilder: (BuildContext _, int __) =>
                    const SizedBox(width: 10),
                itemBuilder: (BuildContext context, int i) => _TrainerCard(
                  coach: rows[i],
                  api: widget.api,
                  tokens: t,
                  onTap: () => widget.onOpenCoach(rows[i].id),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// A gym's cover, or the fallback that stands in for it.
  ///
  /// The picture is read from the same store a gym writes its cover to, so
  /// what a member sees in the list is the cover he would see on the gym's
  /// page. Until the first frame is ready, and if there is no cover at all,
  /// the tone and the initial carry the space, so a card never shows a hole.
  /// Opening a gym from anywhere on this screen remembers it, so the way back
  /// is the page he was reading, not a search he has to repeat.
  void _openGym(String gymId) {
    _recent.record(gymId);
    widget.onOpenGym(gymId);
  }

  Widget _buildGymCard(AppTokens t, Gym g) {
    final bool favourite = _query.favouriteIds.contains(g.id);
    return InkWell(
      onTap: () => _openGym(g.id),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: t.surface,
          // The offer card beside it is rounded; a square gym card in the same
          // list is drift, not a decision. One radius family, from the tokens.
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // The gym's own cover when it has one, and the tone with its
            // first letter when it does not. A big letter is a fallback, not
            // the main visual: a list of letters is a list of placeholders,
            // and the cover is what tells a member he is looking at a gym.
            _GymCover(gym: g, api: widget.api, tokens: t),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          g.name,
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (gymBadgeLabel(g) != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: t.tintAlt,
                            borderRadius: AppRadius.pillAll,
                            border: Border.all(color: t.bannerBorder),
                          ),
                          child: Text(
                            gymBadgeLabel(g)!,
                            style: TextStyle(
                              // Emerald from the tokens, not the older
                              // lighter green that was here before the palette
                              // was settled.
                              color: t.action,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      const SizedBox(width: 6),
                      InkWell(
                        onTap: () => _toggleFavourite(g.id),
                        child: GymIcon(
                          GymIcons.heart,
                          size: 18,
                          filled: favourite,
                          color: favourite ? t.action : t.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(g.specialties, style: AppText.meta(t)),
                  const SizedBox(height: 8),
                  // A Wrap, not a Row: on a 360dp phone the rating and the
                  // distance move to a second line instead of clipping.
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          GymIcon(GymIcons.star,
                              size: 13, color: t.accentInk, filled: true),
                          const SizedBox(width: 4),
                          Text(
                            '${g.rating} (${g.reviews})',
                            style: AppText.meta(t, size: 13),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          GymIcon(GymIcons.navigate,
                              size: 14, color: t.textMuted),
                          const SizedBox(width: 4),
                          Text(g.distanceLabel,
                              style: AppText.meta(t, size: 13)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // On its own line, at the reading edge, with the month as a
                  // word: the price is the line he compares across cards, and a
                  // slash belongs in no Arabic sentence.
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${g.monthPrice} ج.م في الشهر',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppRadius.pillAll,
                    child: LinearProgressIndicator(
                      value: g.occupancy,
                      minHeight: 4,
                      backgroundColor: t.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation<Color>(t.action),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFilterSheet(AppTokens t) async {
    int? maxPrice = _query.maxMonthPrice;
    double? maxKm = _query.maxKm;
    double? minRating = _query.minRating;
    bool trainerOnly = _query.trainerOnly;
    bool womenOnly = _query.womenOnly;
    bool openNowOnly = _query.openNowOnly;
    final Set<String> amenities = <String>{..._query.amenityIds};

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            Widget group(String title, List<Widget> children) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 8),
                    child: Text(
                      title,
                      style: TextStyle(
                        color: t.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Wrap(spacing: 8, runSpacing: 8, children: children),
                ],
              );
            }

            Widget option(
              String label, {
              required bool selected,
              required VoidCallback onTap,
            }) {
              return InkWell(
                borderRadius: AppRadius.pillAll,
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: AppRadius.pillAll,
                    color: selected ? t.tint : t.surfaceAlt,
                    border: Border.all(
                        color: selected ? _labelEmerald(t) : t.border),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selected ? _labelEmerald(t) : t.text,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('فلتر', style: AppText.title(t, size: 20)),
                      Text(
                        'الأسعار بالشهر · النتايج بتتحدّث وانت بتختار',
                        style: AppText.meta(t, size: 13),
                      ),
                      group('السعر الشهري', <Widget>[
                        for (final int cap in <int>[0, 800, 1200, 1600, 2000])
                          option(
                            cap == 0 ? 'أي سعر' : 'لحد $cap',
                            selected: (maxPrice ?? 0) == cap,
                            onTap: () => setSheetState(() {
                              maxPrice = cap == 0 ? null : cap;
                            }),
                          ),
                      ]),
                      group('المسافة', <Widget>[
                        for (final double km in <double>[0, 2, 5])
                          option(
                            km == 0
                                ? 'أي مسافة'
                                : 'أقل من ${km.toStringAsFixed(0)} كم',
                            selected: (maxKm ?? 0) == km,
                            onTap: () => setSheetState(() {
                              maxKm = km == 0 ? null : km;
                            }),
                          ),
                      ]),
                      group('التقييم', <Widget>[
                        for (final double r in <double>[0, 4.5, 4.8])
                          option(
                            r == 0 ? 'أي تقييم' : '$r+',
                            selected: (minRating ?? 0) == r,
                            onTap: () => setSheetState(() {
                              minRating = r == 0 ? null : r;
                            }),
                          ),
                      ]),
                      group('المرافق', <Widget>[
                        for (final (String id, String label) in <(String, String)>[
                          ('pool', 'حمام سباحة'),
                          ('sauna', 'ساونا'),
                          ('classes', 'كلاسات'),
                          ('wifi', 'واي فاي'),
                          ('parking', 'باركنج'),
                          ('open24', '24 ساعة'),
                        ])
                          option(
                            label,
                            selected: amenities.contains(id),
                            onTap: () => setSheetState(() {
                              if (!amenities.remove(id)) {
                                amenities.add(id);
                              }
                            }),
                          ),
                      ]),
                      group('مميزات', <Widget>[
                        option(
                          'مع مدرب',
                          selected: trainerOnly,
                          onTap: () =>
                              setSheetState(() => trainerOnly = !trainerOnly),
                        ),
                        option(
                          'نسائي فقط',
                          selected: womenOnly,
                          onTap: () =>
                              setSheetState(() => womenOnly = !womenOnly),
                        ),
                        option(
                          'فاتح دلوقتي',
                          selected: openNowOnly,
                          onTap: () =>
                              setSheetState(() => openNowOnly = !openNowOnly),
                        ),
                      ]),
                      const SizedBox(height: 20),
                      // Primary first. A Row in a right-to-left sheet lays its
                      // first child on the right, and the right is where the
                      // eye starts: the secondary action used to sit there and
                      // the primary came last.
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: AppButton(
                              label: 'اعرض النتايج',
                              arrow: false,
                              onPressed: () => Navigator.of(sheetContext).pop(),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: AppButton(
                              label: 'امسح',
                              tone: AppButtonTone.outline,
                              arrow: false,
                              onPressed: () => setSheetState(() {
                                maxPrice = null;
                                maxKm = null;
                                minRating = null;
                                trainerOnly = false;
                                womenOnly = false;
                                openNowOnly = false;
                                amenities.clear();
                              }),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    _setQuery(
      _query.copyWith(
        maxMonthPrice: maxPrice,
        maxKm: maxKm,
        minRating: minRating,
        trainerOnly: trainerOnly,
        womenOnly: womenOnly,
        openNowOnly: openNowOnly,
        amenityIds: amenities,
        clearMaxPrice: maxPrice == null,
        clearMaxKm: maxKm == null,
        clearMinRating: minRating == null,
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.tokens, required this.onRetry});

  final AppTokens tokens;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.wifi_off, size: 32, color: tokens.textMuted),
            const SizedBox(height: 12),
            Text(
              'تعذّر تحميل البيانات',
              style: TextStyle(color: tokens.text, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              'تحقّق من الاتصال بالإنترنت، ثم أعد المحاولة.',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.textMuted, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              child: Text('إعادة المحاولة',
                  style: TextStyle(color: tokens.action)),
            ),
          ],
        ),
      ),
    );
  }
}

/// One placement's slot: every live ad it holds, one at a time, each for its
/// own rotation duration. A single ad sits still and shows no dots.
class AdSlot extends StatefulWidget {
  const AdSlot({
    super.key,
    required this.ads,
    required this.onOpenGym,
    required this.onOpenCoach,
    this.demo = false,
    this.onShown,
    this.onTapped,
  });

  final List<SponsoredAd> ads;
  final ValueChanged<String> onOpenGym;
  final ValueChanged<String> onOpenCoach;

  /// Set while the card's data is the seeded demo record, so the card says so
  /// beside its paid label.
  final bool demo;

  /// Called with the ad's id when it becomes the one on screen: the moment a
  /// member has seen it, which is what an impression is.
  final ValueChanged<String>? onShown;

  /// Called with the ad's id when a member opens the card. A view says the ad
  /// was on screen; a tap says it made someone act, and the advertiser's
  /// numbers need both to say anything true.
  final ValueChanged<String>? onTapped;

  @override
  State<AdSlot> createState() => _AdSlotState();
}

class _AdSlotState extends State<AdSlot> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportShown());
  }

  @override
  void didUpdateWidget(AdSlot old) {
    super.didUpdateWidget(old);
    // A second ad can arrive while the card is on screen (the admin just
    // published one). The rotation has to start for it, and the index has to
    // stay inside the list it now has.
    if (old.ads.length != widget.ads.length) {
      if (_index >= widget.ads.length) {
        _index = 0;
      }
      _start();
      WidgetsBinding.instance.addPostFrameCallback((_) => _reportShown());
    }
  }

  void _reportShown() {
    if (!mounted || widget.ads.isEmpty) {
      return;
    }
    widget.onShown?.call(widget.ads[_index].id);
  }

  void _start() {
    _timer?.cancel();
    if (widget.ads.length < 2) {
      return;
    }
    final int seconds = widget.ads[_index].rotationSeconds <= 0
        ? 5
        : widget.ads[_index].rotationSeconds;
    _timer = Timer(Duration(seconds: seconds), () {
      if (!mounted) {
        return;
      }
      setState(() => _index = (_index + 1) % widget.ads.length);
      _reportShown();
      _start();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final SponsoredAd ad = widget.ads[_index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
      child: SurfaceCard(
        key: Key('ad-card-${ad.id}'),
        onTap: () {
          widget.onTapped?.call(ad.id);
          if (ad.target == AdTarget.gym) {
            widget.onOpenGym(ad.targetRef);
          } else if (ad.target == AdTarget.coach ||
              ad.target == AdTarget.nutritionist) {
            widget.onOpenCoach(ad.targetRef);
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Two prices means a discount, and the percentage is computed
            // from the two amounts rather than typed by whoever wrote the ad.
            // One price means no badge and nothing struck through.
            if (ad.priceNew != null &&
                ad.priceOld != null &&
                ad.priceOld! > ad.priceNew!) ...<Widget>[
              Container(
                key: const Key('ad-discount-badge'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: t.danger.withValues(alpha: 0.12),
                  borderRadius: AppRadius.pillAll,
                ),
                child: Text(
                  'خصم ${ltr('${((ad.priceOld! - ad.priceNew!) * 100 / ad.priceOld!).round()}')}%',
                  style: AppText.caption(t, size: 13)
                      .copyWith(color: t.danger),
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (ad.media == AdMedia.video && ad.videoUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('فيديو · ${ad.videoUrl}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(t, size: 13)),
              ),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(ad.headline,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.label(t, size: 14)),
                      const SizedBox(height: 4),
                      Text(ad.offer,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption(t, size: 13)),
                      if (ad.priceNew != null) ...<Widget>[
                        const SizedBox(height: 6),
                        // A price pair has to fit whatever room the card has,
                        // so it shrinks rather than pushes the card sideways.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text('${ad.priceNew} ج.م',
                                  style: AppText.label(t, size: 14)
                                      .copyWith(color: t.action)),
                              if (ad.priceOld != null) ...<Widget>[
                                const SizedBox(width: 6),
                                Text('${ad.priceOld} ج.م',
                                    style: AppText.caption(t, size: 13).copyWith(
                                        decoration:
                                            TextDecoration.lineThrough)),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (ad.countdownEndsAt != null) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          _countdownLabel(ad.countdownEndsAt!, ad.countdownInHours),
                          style: AppText.caption(t, size: 13)
                              .copyWith(color: t.danger),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                // The labels that keep a paid card honest: it is paid for, and
                // while the data behind it is seeded, it is not real.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        border: Border.all(color: t.border),
                        borderRadius: AppRadius.pillAll,
                      ),
                      child: Text('إعلان مدفوع',
                          style: AppText.caption(t, size: 13)),
                    ),
                    if (widget.demo) ...<Widget>[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: t.tint,
                          borderRadius: AppRadius.pillAll,
                          border: Border.all(color: t.border),
                        ),
                        child: Text('بيانات تجريبية',
                            style: AppText.caption(t, size: 13)
                                .copyWith(color: t.textMuted)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            if (widget.ads.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List<Widget>.generate(widget.ads.length, (int i) {
                    return Container(
                      width: i == _index ? 16 : 6,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: i == _index ? t.action : t.border,
                        borderRadius: AppRadius.pillAll,
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _countdownLabel(DateTime ends, bool inHours) {
    final Duration left = ends.difference(DateTime.now());
    if (left.isNegative) {
      return 'خلص العرض';
    }
    if (inHours) {
      return 'فاضل ${left.inHours} ساعة';
    }
    return 'فاضل ${left.inDays} يوم';
  }
}

/// A gym's cover on the home list, with the letter tile as its fallback.
///
/// One widget, three states, the same three a picture slot always has: a cover
/// that has decoded, a cover that is still decoding, and no cover at all. The
/// first and the last are the only ones a member should ever notice, so the
/// middle one shows the fallback rather than an empty box.
class _GymCover extends StatelessWidget {
  const _GymCover({
    required this.gym,
    required this.api,
    required this.tokens,
    this.size = 96,
  });

  final Gym gym;
  final ApiClient api;
  final AppTokens tokens;

  final double size;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final Widget fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: AppRadius.cardAll,
        color: gymTone(t, gym.id),
      ),
      child: Text(
        gymInitial(gym.name),
        style: TextStyle(
          color: t.text,
          fontSize: 34,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return FutureBuilder<Uint8List?>(
      future: api.providerCover(gym.id),
      builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) {
        final Uint8List? bytes = snap.data;
        if (bytes == null) {
          return fallback;
        }
        return ClipRRect(
          borderRadius: AppRadius.cardAll,
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            // Until the first frame is ready the fallback holds the space, so
            // a slow decode never reads as a missing picture.
            frameBuilder:
                (BuildContext _, Widget child, int? frame, bool sync) =>
                    frame == null && !sync ? fallback : child,
            errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
                fallback,
          ),
        );
      },
    );
  }
}

/// One coach on the home row: his photo, his name, what he trains, and what he
/// charges. Tapping him opens his own page, never a gym's.
class _TrainerCard extends StatelessWidget {
  const _TrainerCard({
    required this.coach,
    required this.api,
    required this.tokens,
    required this.onTap,
  });

  final Coach coach;
  final ApiClient api;
  final AppTokens tokens;
  final VoidCallback onTap;

  static const double _width = 152;

  /// Something true about this coach that is not his provider type.
  static String? _trainerLine(Coach c) {
    final String headline = c.headline.trim();
    if (headline.isNotEmpty) {
      return headline;
    }
    if (c.tags.isNotEmpty) {
      return c.tags.take(2).join(' · ');
    }
    final String area = c.area.trim();
    return area.isEmpty ? null : area;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return SizedBox(
      width: _width,
      child: SurfaceCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                _CoachAvatar(coach: coach, api: api, tokens: t),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    coach.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label(t, size: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // What he trains, not what he is. «مدرب» is the row's own heading
            // repeated, which tells a member nothing about the man; his own
            // headline, then his tags, then his area, and the line is left out
            // entirely when he has written none of them.
            if (_trainerLine(coach) != null)
              Text(
                _trainerLine(coach)!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption(t, size: 11),
              ),
            const SizedBox(height: 6),
            // One fact, not two squeezed into 152 pixels: his rating when he
            // has one, otherwise his experience. A card that tries to say both
            // says neither.
            if (coach.reviews > 0)
              Row(
                children: <Widget>[
                  GymIcon(GymIcons.star,
                      size: 12, color: t.accentInk, filled: true),
                  const SizedBox(width: 3),
                  Text(ltr(coach.rating.toStringAsFixed(1)),
                      style: AppText.caption(t, size: 11)),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      '(${ltr('${coach.reviews}')})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption(t, size: 11),
                    ),
                  ),
                ],
              )
            else if (coach.years > 0)
              Text(
                'خبرة ${ltr('${coach.years}')} سنة',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption(t, size: 11),
              ),
            const Spacer(),
            Text(
              '${ltr('${coach.pricePerSession}')} ج.م / حصة',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.label(t, size: 12).copyWith(color: t.action),
            ),
          ],
        ),
      ),
    );
  }
}

/// A coach's own photo, or his initial while there is none.
class _CoachAvatar extends StatelessWidget {
  const _CoachAvatar({
    required this.coach,
    required this.api,
    required this.tokens,
  });

  final Coach coach;
  final ApiClient api;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final Widget fallback = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: gymTone(t, coach.id),
      ),
      child: Text(
        gymInitial(coach.name),
        style: AppText.label(t, size: 15),
      ),
    );
    return FutureBuilder<Uint8List?>(
      future: api.coachPhoto(coach.id),
      builder: (BuildContext context, AsyncSnapshot<Uint8List?> snap) {
        final Uint8List? bytes = snap.data;
        if (bytes == null) {
          return fallback;
        }
        return ClipOval(
          child: Image.memory(
            bytes,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            frameBuilder:
                (BuildContext _, Widget child, int? frame, bool sync) =>
                    frame == null && !sync ? fallback : child,
            errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
                fallback,
          ),
        );
      },
    );
  }
}

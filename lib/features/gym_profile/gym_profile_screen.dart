import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../data/catalogue/firestore_gym_page.dart';
import '../../data/demo_flags.dart';
import '../../models/gym.dart';
import '../../models/gym_gallery.dart';
import '../../models/plan.dart';
import '../../models/provider_dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../util/gallery_photo.dart';
import '../../util/profile_image.dart';
import '../../widgets/app_button.dart';
import '../../widgets/profile_hero.dart';
import '../../widgets/provider_text_sheet.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/sticky_price_bar.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import '../../data/auth/guest_scope.dart';
import '../auth/register_gate.dart';
import '../booking/subscription_gate_screen.dart';
import '../nearby/map_screen.dart';
import '../plans/plans_screen.dart';
import 'widgets/amenity_grid.dart';
import 'widgets/rate_gym_card.dart';
import 'widgets/gym_equipment_section.dart';
import 'widgets/gym_ratings_section.dart';
import 'widgets/branch_card.dart';
import 'widgets/gallery_strip.dart';
import 'gym_gallery_manager.dart';
import 'gym_gallery_viewer.dart';

/// The hours every branch keeps, when they keep the same ones.
///
/// One number for a gym whose three branches open at three different times is a
/// guess dressed as a fact, so a gym whose branches disagree says nothing here
/// and the hours stay on each branch's own card, where each is true.
String sharedHoursLabel(List<GymBranch> branches) {
  if (branches.isEmpty) {
    return '';
  }
  final String first = branches.first.hoursLabel;
  for (final GymBranch b in branches) {
    if (b.hoursLabel != first) {
      return '';
    }
  }
  return first;
}

/// Everything about one gym, laid out as a profile rather than a product page.
///
/// The same shape a coach's page wears: a cover across the top with the round
/// photo overlapping it, the name and its mark on the band beside the photo,
/// the short line, the longer description, what members said about it, and only
/// then the price. The cover and the photo are the gym's own, set from its
/// dashboard; this page shows them and never offers to change them.
class GymProfileScreen extends StatefulWidget {
  const GymProfileScreen({
    super.key,
    required this.api,
    required this.gymId,
    this.viewerProviderId,
  });

  final ApiClient api;
  final String gymId;

  /// The provider this device is signed in as, when it is a provider. The page
  /// is editable only when it is this gym's own: a member, and a provider
  /// looking at somebody else's page, see the same read-only page.
  final String? viewerProviderId;

  @override
  State<GymProfileScreen> createState() => _GymProfileScreenState();
}

/// What the profile needs in one go: the gym and its cheapest plan, so the
/// button can say what the member is walking into.
class _ProfileData {
  const _ProfileData({required this.profile, required this.offers});

  final GymProfile profile;
  final List<PlanOffer> offers;

  /// The offer the page opens its price with: the cheapest one, and the plan
  /// it belongs to. The plan matters as much as the number: a gym whose
  /// cheapest plan is a single day is not a gym that costs that much a month,
  /// and printing «/ الشهر» beside a day price is a wrong price, not a
  /// rounding.
  PlanOffer? get cheapestOffer {
    if (offers.isEmpty) {
      return null;
    }
    return offers.reduce(
      (PlanOffer a, PlanOffer b) => a.price <= b.price ? a : b,
    );
  }

  int get cheapest => cheapestOffer?.price ?? 0;
}

class _GymProfileScreenState extends State<GymProfileScreen> {
  late Future<_ProfileData> _data = _load();
  // The cover is the photo the gym chose from its gallery, and falls back to
  // the single cover it uploaded before it had one.
  late Future<Uint8List?> _cover = widget.api.gymCover(widget.gymId);
  late Future<Uint8List?> _photo = widget.api.providerPhoto(widget.gymId);
  late Future<GymGallery> _gallery = widget.api.gymGallery(widget.gymId);

  final ScrollController _scroll = ScrollController();
  final GlobalKey _priceKey = GlobalKey();

  /// The gym's own dashboard, for the one switch that governs its photo.
  Future<ProviderDashboard>? _dash;

  bool get _isOwner => widget.viewerProviderId == widget.gymId;

  @override
  void initState() {
    super.initState();
    if (_isOwner) {
      _dash = widget.api.providerDashboard(widget.gymId);
    }
  }

  Future<void> _editText(GymProfile profile) async {
    final bool saved = await editProviderText(
      context,
      api: widget.api,
      providerId: widget.gymId,
      name: profile.gym.name,
      headline: profile.gym.specialties,
      bio: profile.about,
      headlineLabel: 'اللي بيقدمه الجيم',
    );
    if (saved && mounted) {
      _retry();
    }
  }

  /// The camera on the cover takes a photo and makes it the cover: it joins
  /// the gallery and is chosen there, so the cover is always one of the gym's
  /// own photos rather than a second picture that only the band knows about.
  Future<void> _editCover() async {
    final List<Uint8List> picked = await pickGalleryPhotos(context);
    if (picked.isEmpty || !mounted) {
      return;
    }
    final Uint8List bytes = await prepareGalleryPhoto(picked.first);
    final GymGallery gallery = await widget.api.gymGallery(widget.gymId);
    final GymPhoto photo = GymPhoto(id: newPhotoId(), bytes: bytes);
    await widget.api.saveGymGallery(
      widget.gymId,
      gallery.withPhoto(photo).withCover(photo.id),
    );
    if (!mounted) {
      return;
    }
    _retry();
  }

  /// The owner's gallery screen. Comes back to the page it left, with whatever
  /// he added already on it.
  Future<void> _manageGallery() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => GymGalleryManager(
          api: widget.api,
          gymId: widget.gymId,
        ),
      ),
    );
    if (mounted) {
      _retry();
    }
  }

  void _openGallery(List<GymPhoto> photos, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) =>
            GymGalleryViewer(photos: photos, initialIndex: index),
      ),
    );
  }

  Future<void> _editPhoto() async {
    final Uint8List? picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) {
      return;
    }
    await widget.api.setProviderPhoto(widget.gymId, picked);
    if (!mounted) {
      return;
    }
    setState(() => _photo = widget.api.providerPhoto(widget.gymId));
  }

  Future<_ProfileData> _load() async {
    // A gym that exists in the database opens from the database: its own name,
    // its own branches, the prices it actually sells. A gym that does not is
    // the demo row it was a moment ago, which is why the mock is still the
    // fallback rather than a second code path.
    if (firestoreGyms && Firebase.apps.isNotEmpty) {
      try {
        final FirestoreGymPage? real =
            await FirestoreGymPage.load(widget.gymId);
        if (real != null) {
          return _ProfileData(profile: real.profile, offers: real.offers);
        }
      } on Object {
        // A read that failed is not a page that failed: the row he tapped is
        // still worth showing.
      }
    }
    final List<Object> results = await Future.wait(<Future<Object>>[
      widget.api.gymProfile(widget.gymId),
      widget.api.planOffers(widget.gymId),
    ]);
    return _ProfileData(
      profile: results[0] as GymProfile,
      offers: results[1] as List<PlanOffer>,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _data = _load();
      _cover = widget.api.gymCover(widget.gymId);
      _photo = widget.api.providerPhoto(widget.gymId);
      _gallery = widget.api.gymGallery(widget.gymId);
    });
  }

  /// The branch on the app's own map, opened on the building rather than on
  /// wherever the member happens to be standing.
  void _openBranchOnMap(GymBranch branch) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => MapScreen(
          api: widget.api,
          focus: MapFocus(
            point: LatLng(branch.lat!, branch.lng!),
            label: branch.name,
            detail: branch.address,
          ),
        ),
      ),
    );
  }

  /// The branch's number in the dialer. Spaces and dashes are stripped: a
  /// `tel:` URI with spaces in it opens the dialer empty on some phones.
  Future<void> _callBranch(GymBranch branch) async {
    final String digits = branch.phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) {
      return;
    }
    await launchUrl(Uri.parse('tel:$digits'));
  }

  void _openPlans(String gymId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            PlansScreen(api: widget.api, gymId: gymId),
      ),
    );
  }

  Future<void> _bookBranch(String branchId) async {
    // The gym page and its prices are open to a guest. Booking one is where an
    // identity starts to matter, and that is the only place he is asked for it.
    if (GuestScope.of(context)) {
      await askToRegister(context, action: 'تشترك');
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => SubscriptionGateScreen(
          api: widget.api,
          gymId: widget.gymId,
          branchId: branchId,
        ),
      ),
    );
  }

  /// What a price is per, in the plan's own words.
  static String _per(PlanPeriod period) {
    switch (period) {
      case PlanPeriod.daily:
        return 'اليوم';
      case PlanPeriod.halfMonth:
        return 'نص شهر';
      case PlanPeriod.monthly:
        return 'الشهر';
      case PlanPeriod.yearly:
        return 'السنة';
    }
  }

  String _plansLabel(_ProfileData data) {
    final PlanOffer? offer = data.cheapestOffer;
    if (offer == null) {
      return 'شوف الخطط والأسعار';
    }
    return 'من ${egp(offer.price)} / ${_per(offer.plan.period)}';
  }

  /// The top of the page, with the owner's camera marks only for the owner.
  Widget _hero(GymProfile profile, String? badge) {
    final Gym gym = profile.gym;
    final String hours = sharedHoursLabel(profile.branches);
    Widget build({bool photoEditable = false}) =>
        ProfileHero(
          name: gym.name,
          headline: gym.specialties,
          line: '${gym.distanceLabel} · '
              '${gym.openNow ? 'مفتوح دلوقتي' : 'مقفول دلوقتي'}'
              '${hours.isEmpty ? '' : ' · $hours'}',
          photo: _photo,
          cover: _cover,
          badge: badge == null ? null : Tag(label: badge, tone: TagTone.accent),
          onEditCover: _isOwner ? _editCover : null,
          // A closed switch simply means no mark: the provider is never told
          // that "management" has not enabled something on his own page.
          onEditPhoto: _isOwner && photoEditable ? _editPhoto : null,
          onEditText: null,
          onSaveName: _isOwner
              ? (String v) => widget.api.setProviderText(profile.gym.id, name: v)
              : null,
          onSaveHeadline: _isOwner
              ? (String v) =>
                  widget.api.setProviderText(profile.gym.id, headline: v)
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

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_ProfileData>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_ProfileData> snap) {
            final _ProfileData? data = snap.data;
            if (data == null) {
              if (snap.hasError) {
                return _ProfileError(tokens: t, onRetry: _retry);
              }
              return Center(
                child: CircularProgressIndicator(color: t.action),
              );
            }
            final GymProfile profile = data.profile;
            final Gym gym = profile.gym;
            final String? badge = gymBadgeLabel(gym);
            return Stack(
              children: <Widget>[
                ListView(
                  controller: _scroll,
                  // Room for the price bar at the foot of the page.
                  padding: const EdgeInsets.only(bottom: 104),
                  children: <Widget>[
                    // The gym's own cover and photo, then its name and mark on
                    // the band itself.
                    _hero(profile, badge),
                    // What the record says about the place, where the page has
                    // a place for it: who it is for, and whether there is
                    // someone to train him. Both come from the gym's own row,
                    // and neither is drawn when it is not true.
                    if (gym.womenOnly ||
                        gym.hasTrainer ||
                        profile.gymType.isNotEmpty ||
                        profile.contactPhone.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg,
                          AppSpace.md,
                          AppSpace.lg,
                          0,
                        ),
                        child: Wrap(
                          spacing: AppSpace.sm,
                          runSpacing: AppSpace.sm,
                          children: <Widget>[
                            if (gym.womenOnly)
                              const Tag(
                                label: 'نساء فقط',
                                tone: TagTone.neutral,
                              ),
                            if (gym.hasTrainer)
                              const Tag(
                                label: 'فيه مدربين',
                                tone: TagTone.neutral,
                              ),
                            // Written by the gym, never derived: an empty type
                            // or an empty number draws nothing.
                            if (profile.gymType.isNotEmpty)
                              Tag(
                                label: profile.gymType,
                                tone: TagTone.neutral,
                              ),
                            if (profile.contactPhone.isNotEmpty)
                              Tag(
                                label: profile.contactPhone,
                                tone: TagTone.neutral,
                              ),
                          ],
                        ),
                      ),
                    // The gym's own photos, right under its cover: a row that
                    // opens any of them full screen. A member sees nothing at
                    // all until the gym has added one, and the owner always
                    // sees the door to add them.
                    FutureBuilder<GymGallery>(
                      future: _gallery,
                      builder: (
                        BuildContext context,
                        AsyncSnapshot<GymGallery> shot,
                      ) {
                        final GymGallery gallery =
                            shot.data ?? GymGallery.empty;
                        if (gallery.isEmpty && !_isOwner) {
                          return const SizedBox.shrink();
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            SectionHeader(
                              title: 'صور الجيم',
                              meta: gallery.isEmpty
                                  ? null
                                  : countLabel(gallery.length, 'صور',
                                      'صورة', 'صورتين'),
                              action: _isOwner ? 'إدارة' : null,
                              onAction: _isOwner ? _manageGallery : null,
                            ),
                            GalleryStrip(
                              photos: gallery.photos,
                              coverId: gallery.coverId,
                              isOwner: _isOwner,
                              onOpen: (int index) =>
                                  _openGallery(gallery.photos, index),
                              onAdd: _isOwner ? _manageGallery : null,
                            ),
                          ],
                        );
                      },
                    ),
                    // The long description the gym writes, and its own rules.
                    Padding(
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
                            // The same size and weight the coach's own
                            // description is set in: two profiles, one voice.
                            // Arabic with a full stop at the end: the
                            // paragraph is told its direction instead of
                            // inheriting one, so the last mark stays with the
                            // word it closes instead of wrapping to the front
                            // of the next line.
                            Directionality(
                              textDirection: TextDirection.rtl,
                              child: Text(profile.about,
                                  textDirection: TextDirection.rtl,
                                  textAlign: TextAlign.right,
                                  style: AppText.body(t, size: 13)),
                            ),
                            if (profile.policies.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 12),
                              for (final String policy in profile.policies)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Icon(
                                        Icons.circle,
                                        size: 5,
                                        color: t.accent,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        // Same reason as the paragraph above:
                                        // a sentence that ends at the margin
                                        // keeps its full stop beside the word.
                                        child: Directionality(
                                          textDirection: TextDirection.rtl,
                                          child: Text(
                                            policy,
                                            textDirection: TextDirection.rtl,
                                            textAlign: TextAlign.right,
                                            style: AppText.meta(t, size: 13),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SectionHeader(title: 'المميزات'),
                    AmenityGrid(amenities: profile.amenities),
                    // What the gym actually has to train on, grouped by muscle.
                    // Nothing at all until the gym writes its board.
                    GymEquipmentSection(gymId: widget.gymId),
                    SectionHeader(
                      title: 'الفروع',
                      meta: countLabel(
                          profile.branches.length, 'فروع', 'فرع', 'فرعين'),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: <Widget>[
                          for (final GymBranch branch in profile.branches)
                            BranchCard(
                              branch: branch,
                              onBook: () => _bookBranch(branch.id),
                              // Only a branch with a verified pin gets the
                              // link: a button that opens a map at no
                              // particular place is worse than no button.
                              onMap: branch.hasVerifiedPin
                                  ? () => _openBranchOnMap(branch)
                                  : null,
                              onCall: branch.phone.trim().isEmpty
                                  ? null
                                  : () => _callBranch(branch),
                            ),
                        ],
                      ),
                    ),
                    // The plans themselves, in the order the brief puts them:
                    // after the branches, before what members said. The page
                    // already read them for the price bar; this is the list.
                    if (data.offers.isNotEmpty) ...<Widget>[
                      SectionHeader(
                        title: 'الخطط',
                        meta: countLabel(data.offers.length, 'خطط', 'خطة',
                            'خطتين'),
                        action: 'الكل',
                        onAction: () => _openPlans(widget.gymId),
                      ),
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                        child: Column(
                          children: <Widget>[
                            for (final PlanOffer offer in data.offers)
                              _PlanRow(
                                offer: offer,
                                onTap: () => _openPlans(widget.gymId),
                              ),
                          ],
                        ),
                      ),
                    ],
                    // What members said, before the price.
                    const SectionHeader(title: 'التقييمات'),
                    GymRatingsSection(
                      api: widget.api,
                      gymId: widget.gymId,
                      listedRating: gym.rating,
                      listedCount: gym.reviews,
                    ),
                    // The member's own rating, under the reviews it adds to.
                    const SectionHeader(title: 'تقييمك'),
                    RateGymCard(api: widget.api, gymId: widget.gymId),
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
                            Text(
                              data.offers.isEmpty
                                  ? 'الأسعار'
                                  : '${egp(data.cheapest)} / '
                                      '${_per(data.cheapestOffer!.plan.period)}',
                              style: AppText.h1(t, size: 22),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              data.offers.isEmpty
                                  ? 'الخطط بتتحدد من الجيم نفسه'
                                  : 'أرخص خطة متاحة · الأسعار من الجيم',
                              style: AppText.meta(t, size: 13),
                            ),
                            // The number here is the cheapest offer, not a
                            // field: a pencil on it would edit a figure nothing
                            // can save. The edit lives where the offers do, and
                            // the card says so.
                            if (_isOwner) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                'السعر بييجي من العروض',
                                key: const Key('gym-price-from-offers'),
                                style: AppText.meta(t, size: 13),
                              ),
                            ],
                            const SizedBox(height: AppSpace.md),
                            AppButton(
                              key: const Key('gym-profile-plans'),
                              label: 'شوف الخطط والأسعار',
                              onPressed: () => _openPlans(widget.gymId),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: StickyPriceBar(
                    controller: _scroll,
                    cardKey: _priceKey,
                    label: _plansLabel(data),
                    cta: 'شوف الخطط',
                    onTap: () => _openPlans(widget.gymId),
                    buttonKey: const Key('gym-profile-plans-bar'),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ProfileError extends StatelessWidget {
  const _ProfileError({required this.tokens, required this.onRetry});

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
              'مش قادرين نجيب بيانات الجيم دلوقتي',
              style: TextStyle(color: tokens.text, fontSize: 15),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              child: Text('جرّب تاني', style: TextStyle(color: tokens.action)),
            ),
          ],
        ),
      ),
    );
  }
}


/// One plan on the gym's page: what it is called, how long it runs, and what
/// it costs. Tapping opens the plans screen, where the member chooses.
class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.offer, required this.onTap});

  final PlanOffer offer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Material(
        color: t.surface,
        borderRadius: AppRadius.cardAll,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.cardAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.md,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(offer.plan.name, style: AppText.label(t, size: 14)),
                      const SizedBox(height: 2),
                      Text(
                        offer.plan.includesTrainer
                            ? '${offer.plan.durationLabel} · مع مدرب'
                            : offer.plan.durationLabel,
                        style: AppText.caption(t, size: 12),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text('${offer.price} جم',
                        style: AppText.label(t, size: 14)),
                    if (offer.discounted)
                      Text(
                        '${offer.listPrice} جم',
                        style: AppText.caption(t, size: 11).copyWith(
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

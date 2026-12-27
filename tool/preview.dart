import 'dart:convert';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/features/loyalty/gym_points_rules_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/features/community/community_screen.dart';
import 'package:gym_reach/features/referrals/referral_screen.dart';
import 'package:gym_reach/data/provider_price_store.dart';
import 'package:gym_reach/features/dashboards/provider_prices_screen.dart';
import 'package:gym_reach/models/priced_item.dart';
import 'package:gym_reach/models/provider_price.dart';
import 'package:gym_reach/util/format.dart';
import 'package:gym_reach/widgets/screen_header.dart';
import 'package:gym_reach/features/nearby/map_screen.dart';
import 'package:gym_reach/features/dashboards/ad_analytics_screen.dart';
import 'package:gym_reach/models/ad_performance.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:gym_reach/models/wger_exercise.dart';
import 'package:gym_reach/models/community_group.dart';
// Design preview harness.
//
// It renders one screen of the app on its own, against the mock data layer, so
// screens can be screenshotted, reviewed and compared across the two token sets
// without walking the whole journey by hand.
//
//   flutter create --platforms=web .    # once: web/ is not in git
//   flutter run -d chrome -t tool/preview.dart
//   flutter build web -t tool/preview.dart
//
// Query parameters:
//   screen  home | gym | plans | booking | booking-branch | booking-date |
//           payment | confirmation | bookings | card | account | training |
//           workout | exercise | nutrition | meals | macros | icons
//           (default home)
//   theme   navy | ivory                                        (default navy)
//
// This file is a development tool. It is not part of the app's runtime and
// nothing in lib/ imports it.

import 'package:gym_reach/features/training/workout_player_screen.dart';
import 'package:gym_reach/features/dashboards/platform_search_screen.dart';
import 'package:gym_reach/features/dashboards/platform_fee_settings_screen.dart';
import 'package:gym_reach/features/account/my_points_screen.dart';
import 'package:gym_reach/features/nearby/nearby_screen.dart';
import 'package:gym_reach/data/coach_media_store.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/features/dashboards/gym_shell_screen.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/features/inbody/inbody_dashboard_screen.dart';
import 'package:gym_reach/features/inbody/inbody_send_screen.dart';
import 'package:gym_reach/data/member_goal_store.dart';
import 'package:gym_reach/models/gym_dash_tab.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/data/referral_store.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/features/dashboards/gym_plans_screen.dart';
import 'package:gym_reach/features/dashboards/admin_home_screen.dart';
import 'package:gym_reach/features/dashboards/platform_plans_screen.dart';
import 'package:gym_reach/features/dashboards/platform_chat_screen.dart';
import 'package:gym_reach/models/money.dart';
import 'package:gym_reach/features/dashboards/reception_check_in_screen.dart';
import 'package:gym_reach/features/notifications/notice_inbox_screen.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/features/training/exercise_library_screen.dart';
import 'package:flutter/material.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/features/account/account_screen.dart';
import 'package:gym_reach/features/account/edit_profile_screen.dart';
import 'package:gym_reach/features/booking/booking_flow_screen.dart';
import 'package:gym_reach/features/chat/chat_list_screen.dart';
import 'package:gym_reach/features/chat/chat_thread_screen.dart';
import 'package:gym_reach/features/confirmation/confirmation_screen.dart';
import 'package:gym_reach/features/membership_card/membership_card_screen.dart';
import 'package:gym_reach/features/coaches/coach_profile_screen.dart';
import 'package:gym_reach/features/coaches/coaches_screen.dart';
import 'package:gym_reach/features/dashboards/admin_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/platform_seed_card.dart';
import 'package:gym_reach/features/dashboards/platform_subscriptions_screen.dart';
import 'package:gym_reach/data/gym_offer_store.dart';
import 'package:gym_reach/data/subscription_store.dart';
import 'package:gym_reach/models/member_subscription.dart';
import 'package:gym_reach/models/gym_offer.dart';
import 'package:gym_reach/features/dashboards/gym_offer_composer.dart';
import 'package:gym_reach/features/dashboards/branch_permissions_screen.dart';
import 'package:gym_reach/features/dashboards/expiring_members_screen.dart';
import 'package:gym_reach/features/dashboards/gym_dashboard_screen.dart';
import 'package:gym_reach/features/dashboards/gym_tabs.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/features/dashboards/provider_list_screen.dart';
import 'package:gym_reach/features/dashboards/provider_application_screen.dart';
import 'package:gym_reach/features/dashboards/provider_review_screen.dart';
import 'package:gym_reach/features/dashboards/member_follow_up_screen.dart';
import 'package:gym_reach/features/ads/full_screen_ad.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/models/gym_ad.dart';
import 'package:gym_reach/data/gym_ad_store.dart';
import 'package:gym_reach/features/dashboards/provider_dashboard_screen.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/models/membership.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/provider_dashboard.dart';
import 'package:gym_reach/models/priced_item.dart';
import 'package:gym_reach/features/auth/sign_in_screen.dart';
import 'package:gym_reach/features/auth/password_reset_screen.dart';
import 'package:gym_reach/features/auth/welcome_screen.dart';
import 'package:gym_reach/features/auth/sign_up_screen.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/features/gyms/gyms_screen.dart';
import 'package:gym_reach/features/nutrition/macro_tracking_screen.dart';
import 'package:gym_reach/features/nutrition/food_log_screen.dart';
import 'package:gym_reach/features/nutrition/member_sheets_screen.dart';
import 'package:gym_reach/features/nutrition/plan_edit_screen.dart';
import 'package:gym_reach/features/nutrition/measurements_screen.dart';
import 'package:gym_reach/features/nutrition/weekly_plan_screen.dart';
import 'package:gym_reach/features/nutrition/meal_plans_screen.dart';
import 'package:gym_reach/features/nutrition/nutrition_dashboard_screen.dart';
import 'package:gym_reach/features/nutrition/nutrition_follow_up_screen.dart';
import 'package:gym_reach/features/nutrition/intake_form_screen.dart';
import 'package:gym_reach/features/payment/payment_screen.dart';
import 'package:gym_reach/features/plans/plans_screen.dart';
import 'package:gym_reach/features/profile/profile_screen.dart';
import 'package:gym_reach/widgets/bottom_nav.dart';
import 'package:gym_reach/features/progress/my_progress_screen.dart';
import 'package:gym_reach/features/progress/progress_screen.dart';
import 'package:gym_reach/features/settings/settings_screen.dart';
import 'package:gym_reach/features/subscription/subscription_screen.dart';
import 'package:gym_reach/features/training/exercise_tracking_screen.dart';
import 'package:gym_reach/features/training/workout_categories_screen.dart';
import 'package:gym_reach/features/training/workout_detail_screen.dart';
import 'package:gym_reach/features/visits/rating_screen.dart';
import 'package:gym_reach/features/visits/visit_history_screen.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:gym_reach/models/visit.dart';
import 'package:gym_reach/models/training.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'preview_media.dart';
import 'package:gym_reach/theme/gym_icons.dart';
import 'package:gym_reach/theme/tokens.dart';

import 'button_sheet.dart';

void main() {
  final Map<String, String> params = Uri.base.queryParameters;
  runApp(
    _Preview(
      screen: params['screen'] ?? 'home',
      themeId: params['theme'] ?? 'navy',
    ),
  );
}

/// The harness as a plain widget, so a test can pump one screen at a narrow
/// width and see the overflow for itself instead of reading a screenshot.
Widget previewApp({required String screen, String themeId = 'navy'}) =>
    _Preview(screen: screen, themeId: themeId);

/// The account the owner-only screens are rendered as. Owner is a record on
/// the device, so the harness writes it before it switches to that account.
const String _ownerAddress = 'member@example.com';

class _Preview extends StatefulWidget {
  const _Preview({required this.screen, required this.themeId});

  final String screen;
  final String themeId;

  @override
  State<_Preview> createState() => _PreviewState();
}

void _noop() {}

class _PreviewState extends State<_Preview> {
  /// The subscriptions the preview member held, so the rating rule can be
  /// shown in both of its honest states: a finished period and a running one.
  final MemorySubscriptionStore _subs = MemorySubscriptionStore();
  /// Reviews the provider did not write himself: three members, three names,
  /// so the profile shows the shape of a reviewed provider rather than an
  /// empty list. A real build reads these from the store the members wrote to.
  late final MemoryCoachMediaStore _coachMedia = MemoryCoachMediaStore()
    ..reviewRows['c-ahmed'] = <CoachReview>[
      CoachReview(
          id: 'r1',
          providerId: 'c-ahmed',
          memberName: 'كريم منصور',
          stars: 5,
          at: DateTime(2026, 11, 2),
          note: 'خطة واضحة وبيتابع كل أسبوع. نزلت 6 كيلو في شهرين.'),
      CoachReview(
          id: 'r2',
          providerId: 'c-ahmed',
          memberName: 'هدى سامي',
          stars: 5,
          at: DateTime(2026, 10, 18),
          note: 'بيشرح الحركة قبل ما تتنفذ، وبيعدّل التمرين على حسب الجسم.'),
      CoachReview(
          id: 'r3',
          providerId: 'c-ahmed',
          memberName: 'أحمد فتحي',
          stars: 4,
          at: DateTime(2026, 9, 30),
          note: 'ممتاز، بس المواعيد بتتأخر شوية في الأسبوع.'),
    ]
    // Fixture: three seeded reviews for the harness only. They are keyed by
    // member id now, because one member leaves one review.
    ..stars['c-ahmed'] = <String, int>{
      'seed-1': 5,
      'seed-2': 5,
      'seed-3': 4,
    }
    ..reviewRows['n-sara'] = <CoachReview>[
      CoachReview(
          id: 'r4',
          providerId: 'n-sara',
          memberName: 'منة الله حسن',
          stars: 5,
          at: DateTime(2026, 11, 5),
          note: 'خطة الأكل بسيطة وبأكل مصري عادي، ونزلت 5 كيلو من غير حرمان.'),
      CoachReview(
          id: 'r5',
          providerId: 'n-sara',
          memberName: 'طارق عبد الله',
          stars: 5,
          at: DateTime(2026, 10, 21),
          note: 'بتتابع كل أسبوع وبترد على الواتساب بسرعة.'),
      CoachReview(
          id: 'r6',
          providerId: 'n-sara',
          memberName: 'سلمى عادل',
          stars: 4,
          at: DateTime(2026, 9, 12),
          note: 'الخطة كويسة، وكنت عايزة تفاصيل أكتر عن المكملات.'),
    ]
    ..stars['n-sara'] = <String, int>{
      'seed-1': 5,
      'seed-2': 5,
      'seed-3': 4,
    }
    // The coach's own photo, the one his dashboard sets.
    ..photos['n-sara'] = base64Decode(kPreviewLogo);

  late final MockApiClient _api = MockApiClient(
    latency: Duration.zero,
    coachMedia: _coachMedia,
    subscriptionStore: _subs,
    // A fixed point stands in for the phone in a render; the app itself asks
    // the device for one fix when the member agrees.
    deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
  );
  final AuthService _auth = MockAuthService(latency: Duration.zero);
  final MockSyncEngine _sync = MockSyncEngine(latency: Duration.zero);
  final PaymentService _payments = MockPaymentService(latency: Duration.zero);
  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  late final ProfilePhoto _photo = ProfilePhoto(_api);
  late AppTokens _tokens =
      widget.themeId == 'ivory' ? const IvoryTokens() : const NavyTokens();

  @override
  void initState() {
    super.initState();
    _photo.load();
    // A provider's own pictures: the cover and the round photo, seeded for the
    // one coach and the one gym the renders show. Every other profile keeps
    // the band and the initial, which is what a provider with no pictures
    // really looks like.
    _seededMedia.then((_) {
      if (mounted) setState(() {});
    });
    // Owner is a device record now, so the harness records it once; every
    // owner screen below then renders the way a claimed device does.
    OwnerRecord().set(_ownerAddress);
  }

  /// Seeds the provider pictures and completes only when they are stored, so
  /// the first frame reads them instead of racing the write.
  late final Future<void> _seededMedia = _seedProviderMedia().then(
    (_) => _seedInBody(),
  );

  /// Four weigh-ins over three months and a target, so the dashboard renders
  /// the shape of a member who is actually tracking something.
  Future<void> _seedInBody() async {
    const List<List<double>> series = <List<double>>[
      <double>[86.2, 26.4, 33.0],
      <double>[85.1, 25.2, 33.6],
      <double>[83.7, 23.8, 34.4],
      <double>[82.4, 22.6, 35.1],
    ];
    for (int i = 0; i < series.length; i++) {
      await _api.saveInBodyReading(InBodyReading(
        id: 'preview-$i',
        memberId: 'GR-4821-77',
        at: DateTime(2026, 9 + i * 1, 1),
        values: <InBodyField, InBodyValue>{
          InBodyField.weight: InBodyValue(value: series[i][0]),
          InBodyField.bodyFatPercent: InBodyValue(value: series[i][1]),
          InBodyField.skeletalMuscle: InBodyValue(value: series[i][2]),
        },
      ));
    }
    // FIXTURE, not his data: these two targets exist so a screenshot of
    // «تقدّمي» has a filled goal card to show. In the app the card shows what
    // he saved through the questionnaire, and nothing until he does.
    await _api.memberGoalSave(
      'GR-4821-77',
      const MemberGoal(targetWeight: 78, targetMuscle: 37),
    );
  }

  Future<void> _seedProviderMedia() async {
    for (final String id in <String>['n-sara', 'iron-house']) {
      // The cover is the provider's to set. The photo sits behind the owner's
      // «صورة البروفايل» switch, so a harness run may be refused it: that is a
      // real state of the app, not a failure of the render.
      try {
        await _api.setProviderCover(id, base64Decode(kPreviewCover));
        await _api.setProviderPhoto(id, base64Decode(kPreviewLogo));
      } on Exception {
        // Leave the picture unset; the page shows the initial.
      }
    }
  }

  Future<void> _communitySample() async {
    await OwnerRecord().set(_ownerAddress);
    await _api.setActiveAccount(_ownerAddress, name: 'محمد');
    if ((await _api.communityGroups(search: 'جروب التمرين')).isEmpty)
      await _api.createCommunityGroup(
          'جروب التمرين', 'training', CommunityScope.platform, '');
  }

  /// Two offers for the gym: one still running, one already finished, so both
  /// states can be seen in one render.
  /// A coach with the shared switches open and one live offer, so the same
  /// surface can be seen on a non-gym dashboard.
  Future<void> _seedCoachOffers() async {
    for (final String grant in <String>[
      'offers',
      'prices',
      'duration',
      'photo'
    ]) {
      await _api.setProviderGrant(
          providerId: 'p-ahmed', grant: grant, enabled: true);
    }
    await GymOfferStore().add(GymOffer(
      id: 'go-coach',
      gymId: 'c-ahmed',
      title: '8 حصص بسعر أقل',
      subtitle: 'حصص فردية، والمواعيد باتفاق.',
      createdAt: DateTime.now(),
      priceBefore: 800,
      priceAfter: 600,
      durationValue: 5,
    ));
  }

  /// Single-flight: a second build reuses the running seed instead of starting
  /// a parallel one that would read-modify-write the same offers.
  Future<void>? _seedRun;

  Future<void> _seedGymOffers() => _seedRun ??= _seedGymOffersOnce();

  Future<void>? _expiringRun;

  static final SponsoredAd _adDemo = SponsoredAd(
    id: 'AD-1',
    gymId: 'iron-house',
    gymName: 'جيم حديد',
    headline: 'أسبوع مجاني لأول 20 مشترك',
    offer: 'سجّل النهاردة وابدأ بكرة، من غير رسوم تسجيل.',
    target: AdTarget.gym,
    targetRef: 'iron-house',
    startsAt: DateTime.now().subtract(const Duration(days: 2)),
    endsAt: DateTime.now().add(const Duration(days: 20)),
    active: true,
  );

  static final SponsoredAd _adDemoVideo = SponsoredAd(
    id: 'AD-2',
    gymId: 'iron-house',
    gymName: 'جيم حديد',
    headline: 'أسبوع مجاني لأول 20 مشترك',
    offer: 'الفيديو بيشتغل بالصوت. زر السماعة فوق بيكتمه.',
    target: AdTarget.external,
    targetRef: 'https://example.com',
    startsAt: DateTime.now().subtract(const Duration(days: 2)),
    endsAt: DateTime.now().add(const Duration(days: 20)),
    active: true,
    media: AdMedia.video,
  );

  Future<void>? _gymAdsRun;
  Future<void> _seedGymAds() => _gymAdsRun ??= () async {
        final GymAdStore store = GymAdStore();
        await store.save(const GymAd(
          id: 'gymad-1',
          gymId: 'iron-house',
          headline: 'أسبوع مجاني لأول 20 مشترك',
          body: 'ابدأ النهاردة، من غير رسوم تسجيل.',
          mediaUrl: 'https://example.com/poster.jpg',
          linkRef: 'iron-house',
        ));
        await store.save(const GymAd(
          id: 'gymad-2',
          gymId: 'iron-house',
          headline: 'خصم على باقة 3 شهور',
          body: 'الفيديو بيوضح الأجهزة والمدربين.',
          media: AdMedia.video,
          mediaUrl: 'https://example.com/ad.mp4',
          linkKind: GymAdLink.external,
          linkRef: 'https://example.com',
          running: false,
        ));
      }();

  Future<void>? _providerLocationRun;

  Future<void> _seedProviderLocation() => _providerLocationRun ??= () async {
        await _api.setActiveAccount('iron.house@gymreach.test');
        // A place on record, so the card shows its registered state.
        await _api.setProviderLocationFromDevice('p-iron');
      }();

  Future<String>? _chatReportRun;

  /// The same seed as [_seedChat], but it hands back whatever went wrong
  /// instead of hiding it.
  Future<String> _seedChatReporting() => _chatReportRun ??= () async {
        final List<String> problems = <String>[];
        try {
          await _api.setActiveAccount('iron.house@gymreach.test');
          await _api.sendPlatformMessage(
              gymId: 'p-iron', body: 'عايزين نعرف مواعيد تجديد الاشتراك.');
        } on Object catch (e) {
          problems.add('gym send: $e');
        }
        try {
          await _api.setActiveAccount('member@example.com');
          await _api.sendPlatformMessage(
              gymId: 'p-iron', body: 'التجديد يوم 15.');
          await _api.platformThread('p-iron');
        } on Object catch (e) {
          problems.add('owner send: $e');
        }
        return problems.join(' | ');
      }();

  Future<void>? _chatRun;

  Future<void> _seedChat() => _chatRun ??= () async {
        // The gym's own message first, then the platform's answer. Each send is
        // guarded so a preview never renders an error page instead of the
        // thread it is meant to show.
        try {
          await _api.setActiveAccount('iron.house@gymreach.test');
          await _api.sendPlatformMessage(
              gymId: 'p-iron',
              body: 'عايزين نعرف مواعيد تجديد الاشتراك الشهر ده.');
        } on Object {
          // Ignored: the render still shows the thread as it stands.
        }
        try {
          await _api.setActiveAccount('member@example.com');
          await _api.sendPlatformMessage(
              gymId: 'p-iron',
              body: 'التجديد يوم 15، وفاتورة الشهر اللي فات وصلت.');
        } on Object {
          // Ignored, same reason.
        }
        await _api.setActiveAccount('member@example.com');
      }();

  Future<void>? _redemptionRun;

  Future<void> _seedRedemption() => _redemptionRun ??= () async {
        await _api.requestPremiumRedemption(gymId: 'iron-house', stars: 120);
        await _api.setActiveAccount('member@example.com');
      }();

  Future<void>? _shareRun;

  /// One member who joined with the gym's code, and the gym rewarding him, so
  /// both sides of the share code can be looked at.
  Future<void> _seedGymShare() => _shareRun ??= () async {
        final ReferralStore refs = ReferralStore();
        final String code = await _api.gymShareCode('iron-house');
        await refs.recordGymSignup('mahmoud@example.com', code, 'محمود عبد الله');
        await _api.setActiveAccount('iron.house@gymreach.test');
        await _api.rewardGymShareMember(
            gymId: 'iron-house', email: 'mahmoud@example.com', points: 30);
        if (widget.screen == 'my-points') {
          await _api.setActiveAccount('mahmoud@example.com', name: 'محمود عبد الله');
        }
      }();

  Future<void>? _paidRun;

  /// One booking paid online, so the admin's cut has a real charge behind it.
  Future<void> _seedPaidBooking() => _paidRun ??= () async {
        final BookingDraft draft = await _draft();
        final PlatformFees fees = await _api.platformFees();
        await _api.createBooking(draft.toRequest(
          method: PaymentMethod.onlineCard,
          cardLast4: '4242',
          split: MoneySplit.of(draft.amount, fees: fees),
        ));
      }();

  Future<void>? _ratingRun;

  /// One subscription record for the preview member: finished when [finished],
  /// still running otherwise.
  Future<void> _seedRating(bool finished) => _ratingRun ??= () async {
        final DateTime now = DateTime.now();
        _subs.rows['GR-4821-77'] = <MemberSubscription>[
          MemberSubscription(
            memberId: 'GR-4821-77',
            gymId: 'iron-house',
            gymName: 'أيرون هاوس',
            startedAt:
                now.subtract(Duration(days: finished ? 60 : 5)),
            endsAt: now.add(Duration(days: finished ? -30 : 25)),
          ),
        ];
      }();

  Future<void> _seedExpiringOffer({bool send = false}) =>
      _expiringRun ??= _seedExpiringOfferOnce(send: send);

  Future<void> _seedExpiringOfferOnce({required bool send}) async {
    for (final String g in <String>[
      'offers',
      'prices',
      'duration',
      'expiring'
    ]) {
      await _api.setProviderGrant(
          providerId: 'p-iron', grant: g, enabled: true);
    }
    await _api.createProviderOffer(
      providerId: 'iron-house',
      title: 'أسبوع بسعر أقل',
      subtitle: 'لأول 20 مشترك، والاشتراك الشهري كامل.',
      priceBefore: 2000,
      priceAfter: 1500,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );
    if (send) {
      await _api.sendOfferToExpiringMember(
          gymId: 'iron-house', memberId: 'GR-4821-77');
    }
  }

  Future<void>? _statsRun;
  bool _statsOn = true;

  Future<void> _seedStats(bool on) {
    _statsOn = on;
    return _statsRun ??= _seedStatsOnce();
  }

  Future<void> _seedStatsOnce() async {
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'stats', enabled: _statsOn);
  }

  Future<void>? _branchRun;
  GymBranch? _branchSeed;

  Future<void> _seedBranches() => _branchRun ??= _seedBranchesOnce();

  Future<void> _seedBranchesOnce() async {
    for (final String g in <String>['branches', 'prices', 'offers', 'photo']) {
      await _api.setProviderGrant(
          providerId: 'p-iron', grant: g, enabled: true);
    }
    await _api.setBranchGrant(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      grant: 'offers',
      enabled: false,
    );
    final GymProfile profile =
        await _api.gymProfile('iron-house', includeClosed: true);
    for (final GymBranch b in profile.branches) {
      if (b.id == 'iron-zamalek') {
        _branchSeed = b;
      }
    }
  }

  Future<void>? _hoursRun;

  Future<void> _seedGymHours() => _hoursRun ??= _seedGymHoursOnce();

  Future<void> _seedGymHoursOnce() async {
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'hours', enabled: true);
    await _api.setBranchHours(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      menOpen: 6 * 60,
      menClose: 23 * 60,
      womenOpen: 13 * 60,
      womenClose: 17 * 60,
    );
    await _api.setBranchHours(
      gymId: 'iron-house',
      branchId: 'iron-maadi',
      menOpen: 7 * 60,
      menClose: 22 * 60,
    );
  }

  Future<void>? _amenityRun;

  Future<void> _seedGymAmenities() => _amenityRun ??= _seedGymAmenitiesOnce();

  Future<void> _seedGymAmenitiesOnce() async {
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'amenities', enabled: true);
    await _api.setGymAmenities(
      gymId: 'iron-house',
      amenityIds: <String>['wifi', 'sauna', 'pool', 'towel', 'open24'],
    );
  }

  Future<void>? _priceRun;

  Future<void> _seedGymPrices() => _priceRun ??= _seedGymPricesOnce();

  Future<void> _seedGymPricesOnce() async {
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await _api.setGymPrices(
        gymId: 'iron-house', dayPrice: 300, monthPrice: 2400);
  }

  Future<void> _seedGymOffersOnce() async {
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'prices', enabled: true);
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'duration', enabled: true);
    await _api.setProviderGrant(
        providerId: 'p-iron', grant: 'photo', enabled: true);
    // Through the API, the way the gym writes one: the member feed reads the
    // same record, so what is written here is what a member sees.
    await _api.createProviderOffer(
      providerId: 'iron-house',
      title: 'أسبوع بسعر أقل',
      subtitle: 'لأول 20 مشترك، والاشتراك الشهري كامل.',
      priceBefore: 2000,
      priceAfter: 1500,
      durationValue: 7,
      durationUnit: OfferDurationUnit.days,
    );
    final GymOffer expired = await _api.createProviderOffer(
      providerId: 'iron-house',
      title: 'عرض الشهر اللي فات',
      subtitle: 'خلصت مدته ومش ظاهر للاعبين.',
      priceBefore: 1800,
      priceAfter: 1200,
      durationValue: 1,
      durationUnit: OfferDurationUnit.hours,
    );
    // Backdated so the finished state can be seen without waiting an hour.
    await GymOfferStore().remove('iron-house', expired.id);
    await GymOfferStore().add(GymOffer(
      id: expired.id,
      gymId: 'iron-house',
      title: expired.title,
      subtitle: expired.subtitle,
      createdAt: DateTime.now().subtract(const Duration(days: 10)),
      priceBefore: 1800,
      priceAfter: 1200,
      durationValue: 3,
    ));
    // The dashboard list reads the store, so read once to refresh it.
    await _api.providerOffers('iron-house');
  }

  Future<void> _seedGymPoints() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gymreach.gymPoints.draft.p-iron',
        '{"enabled":true,"attendance":true,"points":10,"cost":100,"days":7,"admissions":7,"start":"firstAdmission"}');
  }

  late final Future<void> _gymPointsLoaded = _seedGymPoints();

  late final Future<void> _communityLoaded = _communitySample();

  /// A signed-in owner session, so the owner-only block can be reviewed as the
  /// owner sees it. The demo owner ships with the build; it is not the real
  /// owner of any device.
  late final Future<void> _ownerLoaded = _auth
      .signIn(
          email: MockAuthService.demoEmail,
          password: MockAuthService.demoPassword)
      .then<void>((_) async {
    await _api.setActiveAccount(MockAuthService.demoEmail, name: 'محمد');
  }).catchError((Object _) {});

  /// The owner's own page, in a build that carries a claim code: the record is
  /// written for the account that is signed in, which is how a claimed device
  /// looks after a relaunch.
  late final Future<void> _claimedOwner = _auth
      .signUp(
          name: 'محمد سامح',
          email: _ownerAddress,
          password: 'preview-key-123',
          city: 'القاهرة',
          area: 'المعادي')
      .then<void>((_) async {
    await OwnerRecord().set(_ownerAddress);
    await _api.setActiveAccount(_ownerAddress, name: 'محمد سامح');
  }).catchError((Object _) async {
    // A second load of the harness in the same browser profile finds the
    // account already there, so the sign-up is refused. Signing in is the same
    // session the first load had, and the render should not differ between the
    // first shot and the second.
    await _auth.signIn(email: _ownerAddress, password: 'preview-key-123');
    await OwnerRecord().set(_ownerAddress);
    await _api.setActiveAccount(_ownerAddress, name: 'محمد سامح');
  });

  late final Future<void> _referralLoaded = _auth
      .signUp(
          name: 'عضو تجريبي',
          email: 'trial@example.com',
          password: 'preview-key-123',
          city: 'القاهرة',
          area: '')
      .then<void>((_) {})
      .catchError((Object _) async {
    await _auth.signIn(email: 'trial@example.com', password: 'preview-key-123');
  });

  @override
  void dispose() {
    _tab.dispose();
    _photo.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    setState(() {
      _tokens = _tokens.isDark ? const IvoryTokens() : const NavyTokens();
    });
  }

  bool _seedPrice = false;

  Future<void> _writePrice() async {
    if (!_seedPrice) {
      return;
    }
    _seedPrice = false;
    await ProviderPriceStore().write(
      'c-ahmed',
      const ProviderPrice(
        priced: PricedItem(price: 1450, priceBefore: 1800),
        unit: PriceUnit.session,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      auth: _auth,
      child: PaymentScope(
        payments: _payments,
        child: SyncScope(
          engine: _sync,
          child: TokensScope(
            tokens: _tokens,
            child: PhotoScope(
              photo: _photo,
              child: AppTabs(
                openTab: (int index) => _tab.value = index,
                child: MaterialApp(
                  scrollBehavior: const AppScrollBehavior(),
                  debugShowCheckedModeBanner: false,
                  theme: buildAppTheme(_tokens),
                  builder: (BuildContext context, Widget? child) {
                    return Directionality(
                      textDirection: TextDirection.rtl,
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                  home: FutureBuilder<void>(
                    future: _seededMedia,
                    builder: (BuildContext context, AsyncSnapshot<void> seed) =>
                        seed.connectionState == ConnectionState.done
                            ? _screen()
                            : const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _screen() {
    switch (widget.screen) {
      case 'home-no-gym':
        // The state a brand new member is in until he chooses.
        return _Seed(
          seed: () async {
            final Member me = await _api.currentMember();
            await _api.clearHomeGym(memberId: me.id);
          },
          builder: () => AppShell(
            api: _api,
            tab: _tab,
            onToggleTheme: _toggleTheme,
          ),
        );
      case 'gyms':
        return GymsScreen(api: _api);
      case 'gyms-failed':
        // The same screen with the one call it makes refusing: the failure
        // state has to be looked at, because a failure that looks like loading
        // is the fault this panel exists to end.
        return GymsScreen(api: _RefusingGymsApi());
      case 'gyms-pick':
        return GymsScreen(api: _api, pickMode: true);
      case 'gym':
        return GymProfileScreen(api: _api, gymId: 'iron-house');
      case 'gym-owner':
        // The gym looking at its own page: the camera marks are its own.
        return GymProfileScreen(
          api: _api,
          gymId: 'iron-house',
          viewerProviderId: 'iron-house',
        );
      case 'coach-owner':
        return CoachProfileScreen(
          api: _api,
          coachId: 'n-sara',
          viewerProviderId: 'n-sara',
        );
      case 'gym-bare':
        // The same page for a gym that has set no cover and no photo.
        return GymProfileScreen(api: _api, gymId: 'gym-24');
      case 'gym-rating':
      case 'gym-rating-blocked':
        // The member's own rating on the gym page: offered when a period was
        // completed, explained when it was not.
        return FutureBuilder<void>(
          future: _seedRating(widget.screen == 'gym-rating'),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymProfileScreen(api: _api, gymId: 'iron-house')
              : const SizedBox.shrink(),
        );
      case 'gym-no-classes':
        return GymProfileScreen(api: _api, gymId: 'gym-24');
      case 'plans':
        return PlansScreen(api: _api, gymId: 'iron-house');
      case 'plans-gym-offer':
        // The gym's live offer priced on the plan it discounts.
        return FutureBuilder<void>(
          future: _seedGymOffers(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? PlansScreen(api: _api, gymId: 'iron-house')
              : const SizedBox.shrink(),
        );
      case 'booking':
        return BookingFlowScreen(
          api: _api,
          gymId: 'iron-house',
          planId: 'm',
          branchId: 'iron-zamalek',
        );
      case 'booking-branch':
        return BookingFlowScreen(
          api: _api,
          gymId: 'iron-house',
          planId: 'm',
          initialStep: 1,
        );
      case 'booking-offer-review':
        // The review step a member reaches from the gym's live offer.
        return FutureBuilder<void>(
          future: _seedGymOffers(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? BookingFlowScreen(
                  api: _api,
                  gymId: 'iron-house',
                  planId: 'm',
                  branchId: 'iron-zamalek',
                  initialStep: 2,
                )
              : const SizedBox.shrink(),
        );
      case 'booking-review':
        return BookingFlowScreen(
          api: _api,
          gymId: 'iron-house',
          planId: 'm',
          branchId: 'iron-zamalek',
          initialStep: 2,
        );
      case 'nearby':
      case 'nearby-unranked':
        // The same list, ranked and not, so both states can be looked at.
        return FutureBuilder<void>(
          future: _api.setLocationConsent(
            granted: widget.screen == 'nearby',
            city: 'القاهرة',
            area: widget.screen == 'nearby' ? 'المعادي' : '',
          ),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? NearbyScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'platform-chat':
        // The platform's thread with one gym, as both sides read it. Any
        // failure in the seed is put on the page rather than swallowed, so a
        // render that comes back empty says why.
        return FutureBuilder<String>(
          future: _seedChatReporting(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? Column(
                  children: <Widget>[
                    if ((snap.data ?? '').isNotEmpty)
                      Container(
                        color: const Color(0xFFB3261E),
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          'seed: ${snap.data}',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                              color: Color(0xFFFFFFFF), fontSize: 10),
                        ),
                      ),
                    Expanded(
                      child: PlatformChatScreen(
                          api: _api, gymId: 'p-iron', title: 'أيرون هاوس'),
                    ),
                  ],
                )
              : const SizedBox.shrink(),
        );
      case 'gym-redemption':
      case 'admin-redemption':
        // The gym asks, then the owner's list carries the ask with the days
        // field only the platform fills.
        return FutureBuilder<void>(
          future: _seedRedemption(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? (widget.screen == 'gym-redemption'
                  ? GymDashboardScreen(api: _api)
                  : AdminDashboardScreen(api: _api))
              : const SizedBox.shrink(),
        );
      case 'my-points':
        // The member's own points, per gym, with the entries behind each one.
        return FutureBuilder<void>(
          future: _seedGymShare(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? MyPointsScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-share':
        // The gym's side of the same code: who joined with it, what they got.
        return FutureBuilder<void>(
          future: _seedGymShare(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'admin-providers':
        // الجيمات: the list, with the add-by-number action above it.
        return ProviderListScreen(api: _api, kind: ProviderKind.gym);
      case 'provider-invite':
        // The invite sheet, with the number the provider registers with.
        return Scaffold(
          backgroundColor: const Color(0xFF101C2C),
          body: SafeArea(child: ProviderInviteSheet(api: _api)),
        );
      case 'branch-edit':
        // A branch's own screen, signed in as the gym that owns it.
        return FutureBuilder<void>(
          future: _api.setActiveAccount('iron.house@gymreach.test'),
          builder: (_, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const SizedBox.shrink();
            }
            return FutureBuilder<GymProfile>(
              future: _api.gymProfile('p-iron'),
              builder: (_, p) {
                final GymProfile? profile = p.data;
                if (profile == null || profile.branches.isEmpty) {
                  return const SizedBox.shrink();
                }
                return BranchPermissionsScreen(
                  api: _api,
                  gymId: 'p-iron',
                  branch: profile.branches.first,
                  gymGrants: grantsFor(ProviderKind.gym),
                );
              },
            );
          },
        );
      case 'plans-editor':
        return FutureBuilder<void>(
          future: _api.setActiveAccount('member@example.com'),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? PlatformPlansScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'admin-home':
        // The admin's front door, signed in as the platform owner.
        return FutureBuilder<void>(
          future: _api.setActiveAccount('member@example.com'),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? AdminHomeScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-plans':
        // The gym's plan page, on the seeded durations.
        return FutureBuilder<void>(
          future: _api.setActiveAccount('iron.house@gymreach.test'),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymPlansScreen(
                  api: _api, gymId: 'p-iron', gymName: 'أيرون هاوس')
              : const SizedBox.shrink(),
        );
      case 'provider-detail':
        // One provider's page: its grants and its dashboard switch.
        return ProviderDetailScreen(api: _api, providerId: 'p-iron');
      case 'provider-closed':
        // What the provider sees while the platform has its dashboard closed.
        return const ProviderAccessClosedScreen(onSignOut: _noop);
      case 'platform-fees':
        // The owner's commission settings, opened on the labelled example.
        return FutureBuilder<void>(
          future: _api.setActiveAccount('member@example.com'),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? PlatformFeeSettingsScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'platform-cut':
        // What the platform took against what providers received, from a paid
        // charge the preview actually records.
        return FutureBuilder<void>(
          future: _seedPaidBooking(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? AdminDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'payment':
        return _Await<BookingDraft>(
          future: _draft(),
          builder: (BookingDraft draft) =>
              PaymentScreen(api: _api, draft: draft),
        );
      case 'confirmation':
        return _Await<Booking>(
          future: _booking(),
          builder: (Booking booking) => ConfirmationScreen(booking: booking),
        );
      case 'platform-search':
        return PlatformSearchScreen(api: _api);
      case 'reception-phone':
        return ReceptionCheckInScreen(
            api: _api, gymId: 'iron-house', onCheckIn: () {});
      case 'notice-inbox':
        return NoticeInboxScreen(
            api: _api,
            scope: const NoticeScope(NoticeRole.member, 'GR-4821-77'));
      case 'gym-dashboard':
        return GymDashboardScreen(api: _api);
      case 'gym-dashboard-offers-off':
        // The owner's switch off: the offers section must show no control and
        // say why, so the closed state can be looked at, not just tested.
        return FutureBuilder<void>(
          future: _api
              .setProviderGrant(
                  providerId: 'p-iron', grant: 'offers', enabled: false)
              .then<void>((_) {}),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-dashboard-preview':
        return GymDashboardScreen(api: _api, preview: true);
      case 'coach-offers':
        return FutureBuilder<void>(
          future: _seedCoachOffers(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? ProviderDashboardScreen(api: _api, providerId: 'c-ahmed')
              : const SizedBox.shrink(),
        );
      case 'ad-fullscreen':
        // The full-screen ad at its gate: the close control does not exist
        // yet, and the countdown says how long is left.
        return FullScreenAdScreen(
          ad: _adDemo,
          onOpenTarget: (_) {},
        );
      case 'ad-fullscreen-video':
        return FullScreenAdScreen(
          ad: _adDemoVideo,
          onOpenTarget: (_) {},
        );
      case 'coach-preview':
        // The owner's preview of a coach's own dashboard, banner and all.
        return ProviderDashboardScreen(
            api: _api, providerId: 'c-ahmed', preview: true);
      case 'nutrition-preview':
        return ProviderDashboardScreen(
            api: _api, providerId: 'n-sara', preview: true);
      case 'supplement-preview':
        // The supplements dashboard: ads and the page, no catalogue behind it.
        return ProviderDashboardScreen(
            api: _api, providerId: 'vita-sport', preview: true);
      case 'coach-dashboard':
        return ProviderDashboardScreen(api: _api, providerId: 'c-ahmed');
      case 'nutrition-dashboard':
        return ProviderDashboardScreen(api: _api, providerId: 'n-sara');
      case 'platform-seed':
        // The seed card on its own: the admin dashboard stops at its loading
        // spinner in this harness, and a button nobody has looked at is not
        // finished.
        return Scaffold(
          backgroundColor: const NavyTokens().background,
          body: SafeArea(
            child: Center(
              child: PlatformSeedCard(api: _api),
            ),
          ),
        );
      case 'platform-subscriptions':
        // The revenue screen on its own, signed in as the owner: who paid, by
        // code, and the branch each payment is for.
        return FutureBuilder<void>(
          future: _claimedOwner,
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? PlatformSubscriptionsScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'admin-dashboard':
        // Signed in as the owner before the panel is built: the panel asks the
        // platform for the numbers, and an account without the grant gets a
        // sentence instead of a screen.
        return FutureBuilder<void>(
          future: _claimedOwner,
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? AdminDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-offer-composer':
        // The composer on its own, with prices and a duration open, so the
        // fields can be looked at without walking the flow.
        return Scaffold(
          backgroundColor: const NavyTokens().background,
          body: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: GymOfferComposerSheet(
                api: _api,
                providerId: 'iron-house',
                pricesEnabled: true,
                durationEnabled: true,
              ),
            ),
          ),
        );
      case 'home-gym-offer':
        // The gym's own offer as the member sees it on home.
        return FutureBuilder<void>(
          future: _seedGymOffers(),
          builder: (_, snap) => snap.hasError
              ? Center(child: Text('SEED ERROR: ${snap.error}'))
              : snap.connectionState == ConnectionState.done
                  ? CustomerHomeScreen(
                      api: _api,
                      onOpenGym: (String _) {},
                      onOpenCoach: (String _) {},
                      onOpenAccount: () {},
                    )
                  : const SizedBox.shrink(),
        );
      case 'expiring-offer':
        // The gym's list of members close to their last day, with the offer
        // action on each row.
        return FutureBuilder<void>(
          future: _seedExpiringOffer(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? ExpiringMembersScreen(
                  api: _api,
                  providerId: 'iron-house',
                  providerName: 'أيرون هاوس',
                )
              : const SizedBox.shrink(),
        );
      case 'member-inbox-offer':
        // What that member finds in his in-app inbox.
        return FutureBuilder<void>(
          future: _seedExpiringOffer(send: true),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? NoticeInboxScreen(
                  api: _api,
                  scope: NoticeScope(NoticeRole.member, 'GR-4821-77'),
                )
              : const SizedBox.shrink(),
        );
      case 'gym-stats-on':
      case 'gym-stats-off':
        // The numbers section behind «الإحصائيات والإيراد».
        return FutureBuilder<void>(
          future: _seedStats(widget.screen == 'gym-stats-on'),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-branches':
        // The gym's branches as doors, one of them already narrowed.
        return FutureBuilder<void>(
          future: _seedBranches(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'branch-permissions':
        // One branch's own permissions, under the gym's.
        return FutureBuilder<void>(
          future: _seedBranches(),
          builder: (_, snap) {
            final GymBranch? branch = _branchSeed;
            if (snap.connectionState != ConnectionState.done ||
                branch == null) {
              return const SizedBox.shrink();
            }
            return BranchPermissionsScreen(
              api: _api,
              gymId: 'iron-house',
              branch: branch,
              gymGrants: grantsFor(ProviderKind.gym),
            );
          },
        );
      case 'gym-hours':
        // Each branch's men's and women's hours, as the gym set them.
        return FutureBuilder<void>(
          future: _seedGymHours(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-hours-page':
        // What the member reads on the same branch afterwards.
        return FutureBuilder<void>(
          future: _seedGymHours(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymProfileScreen(api: _api, gymId: 'iron-house')
              : const SizedBox.shrink(),
        );
      case 'gym-amenities':
        // The gym's own amenities, picked from the app's list.
        return FutureBuilder<void>(
          future: _seedGymAmenities(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'gym-page-prices':
        // The gym's page after it set its own prices: the footer CTA has to
        // read the lowest of its own plans, not a number of ours.
        return FutureBuilder<void>(
          future: _seedGymPrices(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymProfileScreen(api: _api, gymId: 'iron-house')
              : const SizedBox.shrink(),
        );
      case 'gym-amenities-page':
        // What the member's gym page shows after that save.
        return FutureBuilder<void>(
          future: _seedGymAmenities(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymProfileScreen(api: _api, gymId: 'iron-house')
              : const SizedBox.shrink(),
        );
      case 'gym-prices':
        // The gym's own day and month prices, as it set them.
        return FutureBuilder<void>(
          future: _seedGymPrices(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'plans-gym-prices':
        // The member's plans priced from the gym's own numbers.
        return FutureBuilder<void>(
          future: _seedGymPrices(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? PlansScreen(api: _api, gymId: 'iron-house')
              : const SizedBox.shrink(),
        );
      case 'gym-offers-states':
        // An active offer counting down and a finished one kept faded.
        return FutureBuilder<void>(
          future: _seedGymOffers(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'admin-provider-gym':
        return ProviderDetailScreen(api: _api, providerId: 'p-iron');
      case 'admin-provider-coach':
        return ProviderDetailScreen(api: _api, providerId: 'p-ahmed');
      case 'admin-coach-list':
        return ProviderListScreen(api: _api, kind: ProviderKind.coach);
      case 'admin-gym-list':
        return ProviderListScreen(api: _api, kind: ProviderKind.gym);
      case 'admin-review':
        return ProviderReviewScreen(
          api: _api,
          application: const ProviderApplication(
            id: 'app-1',
            name: 'كابتن طارق منصور',
            kind: ProviderKind.coach,
            area: 'مدينة نصر',
            submitted: 'من ٣ أيام',
            certificates: <String>[
              'شهادة تدريب معتمدة - ٢٠٢١',
              'شهادة إسعافات أولية - ٢٠٢٥',
              'كارنيه نقابة',
            ],
          ),
        );
      case 'intake':
        return _Seed(
          seed: () async {
            await _api.subscribeToNutrition('n-sara');
            await _api.openIntake('me');
          },
          builder: () => IntakeFormScreen(api: _api),
        );
      case 'intake-closed':
        return IntakeFormScreen(api: _api);
      case 'nutrition-follow':
        return NutritionFollowUpScreen(api: _api);
      case 'nutrition-follow-subbed':
        return _Seed(
          seed: () => _api.subscribeToNutrition('n-sara'),
          builder: () => NutritionFollowUpScreen(api: _api),
        );
      case 'nutrition-follow-open':
        return _Seed(
          seed: () async {
            await _api.subscribeToNutrition('n-sara');
            await _api.openIntake('me');
          },
          builder: () => NutritionFollowUpScreen(api: _api),
        );
      case 'follow-up':
        return MemberFollowUpScreen(
          member: const FollowUpMember(
            id: 'm-3',
            name: 'محمد سامح',
            subscription: 'شهري',
            since: 'من ١٢ نوفمبر',
            stage: FollowUpStage.planDue,
            week: 'الأسبوع ٣ من ٤',
          ),
        );
      case 'chats':
        // A preview stands in for a member who has paid; the mock hands out the
        // grant the same way the demo activation button does.
        _api.grant(Grant.premium);
        return ChatListScreen(api: _api);
      case 'chats-locked':
        _api.revoke(Grant.premium);
        return ChatListScreen(api: _api);
      case 'chat-thread':
        return ChatThreadScreen(
          api: _api,
          threadId: 'ch-ahmed',
          title: 'أحمد شعبان',
          subtitle: 'مدرب',
        );
      case 'welcome':
        return WelcomeScreen(auth: _auth);
      case 'signin':
        return SignInScreen(auth: _auth);
      case 'signup':
        return SignUpScreen(auth: _auth);
      case 'coaches':
        return CoachesScreen(api: _api);
      case 'nutritionists':
        // The list as the member reaches it from the nutrition screen: the
        // segment already on nutritionists.
        return CoachesScreen(
            api: _api, startAt: CoachSpecialty.nutritionist);
      case 'coach':
        return CoachProfileScreen(api: _api, coachId: 'n-sara');
      case 'inbody-confirm':
        // A clean read of a printed report, with the picture beside it.
        return InBodyConfirmScreen(
          api: _api,
          memberId: 'GR-4821-77',
          read: parseInBodyText(_inbodyClean),
          photoBytes: base64Decode(kPreviewCover),
        );
      case 'gym-shell':
        return GymShellScreen(api: _api, gymId: 'iron-house');
      case 'gym-shell-clients':
        return GymShellScreen(
          api: _api,
          gymId: 'iron-house',
          initialTab: GymDashTab.clients,
        );
      case 'inbody-dashboard':
        return InBodyDashboardScreen(api: _api, memberId: 'GR-4821-77');
      case 'inbody-send':
        return InBodySendScreen(
          api: _api,
          memberId: 'GR-4821-77',
          reading: InBodyReading(
            id: 'preview-send',
            memberId: 'GR-4821-77',
            at: DateTime(2026, 12, 14),
            values: <InBodyField, InBodyValue>{
              InBodyField.weight: InBodyValue(value: 82.4),
              InBodyField.bodyFatPercent: InBodyValue(value: 22.6),
              InBodyField.skeletalMuscle: InBodyValue(value: 35.1),
            },
          ),
        );
      case 'inbody-shaky':
        // A read the camera was not sure of: two numbers shaky, one missing.
        return InBodyConfirmScreen(
          api: _api,
          memberId: 'GR-4821-77',
          read: parseInBodyText(_inbodyShaky),
          photoBytes: base64Decode(kPreviewCover),
        );
      case 'coach-bare':
        // The same page for a provider who has set no cover and no photo.
        return CoachProfileScreen(api: _api, coachId: 'c-ahmed');
      case 'bookings':
        // The subscriptions live on the card now: the old list is this tab.
        return MembershipCardScreen(api: _api, onOpenGym: (_) {});
      case 'prices':
        // The provider's own price screen, with a pair already saved so the
        // preview and the card's own line can be seen together.
        _seedPrice = true;
        return FutureBuilder<void>(
          future: _writePrice(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? const ProviderPricesScreen(
                  providerId: 'c-ahmed', defaultUnit: PriceUnit.session)
              : const SizedBox.shrink(),
        );
      case 'coaches-priced':
        // The list as a member sees it once the coach set a pair: his new
        // price, the old one struck through, and the discount off the two.
        _seedPrice = true;
        return FutureBuilder<void>(
          future: _writePrice(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? CoachesScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'card-first-day':
        // Inside the first day: ending it is offered, as a small grey link.
        _api.membershipStartedAt =
            DateTime.now().subtract(const Duration(hours: 3));
        return MembershipCardScreen(api: _api, onOpenGym: (_) {});
      case 'card-after-first-day':
        // Twenty-six hours in: the link is gone, and the card has no actions.
        _api.membershipStartedAt =
            DateTime.now().subtract(const Duration(hours: 26));
        return MembershipCardScreen(api: _api, onOpenGym: (_) {});
      case 'bookings-upcoming':
        // A booking that has not started yet: the one case where a member can
        // call it off, and the only place the cancel control shows.
        return _Seed(
          seed: () async {
            final GymProfile profile = await _api.gymProfile('iron-house');
            final List<PlanOffer> offers = await _api.planOffers('iron-house');
            final PlanOffer offer =
                offers.firstWhere((PlanOffer o) => o.plan.id == 'm');
            await _api.createBooking(
              BookingRequest(
                gymId: 'iron-house',
                branchId: profile.branches.first.id,
                planId: offer.plan.id,
                startDate: DateTime.now().add(const Duration(days: 10)),
                paymentMethod: PaymentMethod.onlineCard,
                cardLast4: '4242',
              ),
            );
          },
          builder: () => MembershipCardScreen(api: _api, onOpenGym: (_) {}),
        );
      case 'bookings-cancelled':
        return _Seed(
          seed: () => _api.cancelBooking('BK-1001'),
          builder: () => MembershipCardScreen(api: _api, onOpenGym: (_) {}),
        );
      case 'card-frozen':
        return _Seed(
          seed: () => _api.holdMembership(
            membershipId: 'MS-2026-1201',
            start: DateTime.now(),
            days: 14,
          ),
          builder: () =>
              MembershipCardScreen(api: _api, onOpenGym: (String _) {}),
        );
      case 'card':
        // The running membership and the row it should leave in the ledger,
        // seeded together: the card is one record of what he bought, so a
        // render that shows the subscription with an empty ledger is a render
        // of a state the app cannot produce.
        return FutureBuilder<void>(
          future: _seedRating(false),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? MembershipCardScreen(api: _api, onOpenGym: (String _) {})
              : const SizedBox.shrink(),
        );
      case 'card-end':
        // The confirm step, rendered as it lands over the card.
        return _Await<HomeFeed>(
          future: _api.homeFeed(),
          builder: (HomeFeed feed) => _EndSheetPreview(
            membership: feed.membership!,
          ),
        );
      case 'reset':
        return PasswordResetScreen(auth: _auth);
      case 'account':
        return AccountScreen(api: _api, onToggleTheme: _toggleTheme);
      case 'account-claimed':
        return FutureBuilder<void>(
            future: _claimedOwner,
            builder: (_, snap) => snap.connectionState == ConnectionState.done
                ? AccountScreen(api: _api, onToggleTheme: _toggleTheme)
                : const SizedBox.shrink());
      case 'account-owner':
        return FutureBuilder<void>(
            future: _ownerLoaded,
            builder: (_, snap) => snap.connectionState == ConnectionState.done
                ? AccountScreen(api: _api, onToggleTheme: _toggleTheme)
                : const SizedBox.shrink());
      case 'edit-profile':
        return EditProfileScreen(api: _api, auth: _auth);
      case 'gym-application':
        return ProviderApplicationScreen(api: _api);
      case 'provider-location':
        // The provider's own location card, with a place already registered.
        return FutureBuilder<void>(
          future: _seedProviderLocation(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? ProviderDashboardScreen(api: _api, providerId: 'p-iron')
              : const SizedBox.shrink(),
        );
      case 'provider-detail':
        return ProviderDetailScreen(api: _api, providerId: 'p-iron');
      case 'provider-supplements':
        return ProviderDetailScreen(api: _api, providerId: 'p-vita');
      case 'gym-ads-tab':
        // Seeded so the tab has one ad to look at: the store starts empty for
        // a real gym.
        return FutureBuilder<void>(
          future: _seedGymAds(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? GymDashboardScreen(
                  api: _api, gymId: 'iron-house', initialTab: GymTab.ads)
              : const SizedBox.shrink(),
        );
      case 'gym-settings-tab':
        return GymDashboardScreen(
            api: _api, gymId: 'iron-house', initialTab: GymTab.settings);
      case 'gym-search-tab':
        return GymDashboardScreen(
            api: _api, gymId: 'iron-house', initialTab: GymTab.search);
      case 'gym-points':
        return FutureBuilder<void>(
            future: _gymPointsLoaded,
            builder: (_, snap) => snap.connectionState == ConnectionState.done
                ? const GymPointsRulesScreen(gymId: 'p-iron')
                : const SizedBox.shrink());
      case 'community':
        return FutureBuilder<void>(
            future: _communityLoaded,
            builder: (_, snap) => snap.connectionState == ConnectionState.done
                ? CommunityScreen(api: _api)
                : const SizedBox.shrink());
      case 'referral':
        return FutureBuilder<void>(
            future: _referralLoaded,
            builder: (_, snap) => snap.connectionState == ConnectionState.done
                ? const ReferralScreen()
                : const SizedBox.shrink());
      case 'workout-player':
        return FutureBuilder(
            future: _api.workout('full-body'),
            builder: (_, snap) => snap.hasData
                ? WorkoutPlayerScreen(
                    api: _api, workout: snap.data!, memberId: 'GR-4821-77')
                : const SizedBox.shrink());
      case 'ad-analytics':
        // Harness fixtures: three ads with made-up numbers, labelled on the
        // screen as such. A real account reads its own documents.
        return AdAnalyticsScreen(
          providerId: 'iron-house',
          fixture: true,
          load: () async {
            final DateTime now = DateTime.now();
            SponsoredAd ad(String id, String headline, int cap, int spent) =>
                SponsoredAd(
                  id: id,
                  gymId: 'iron-house',
                  gymName: 'أيرون هاوس',
                  headline: headline,
                  offer: 'لأول ٢٠ مشترك',
                  target: AdTarget.gym,
                  targetRef: 'iron-house',
                  startsAt: now.subtract(const Duration(days: 6)),
                  endsAt: now.add(const Duration(days: 8)),
                  active: true,
                  impressionsCap: cap,
                  spentEgp: spent,
                );
            return AdPortfolio(rows: <AdPerformance>[
              AdPerformance(
                  ad: ad('A', 'أسبوع مجاني لأول ٢٠ مشترك', 1000, 412),
                  impressions: 412,
                  taps: 18,
                  firstAt: now.subtract(const Duration(days: 6)),
                  lastAt: now),
              AdPerformance(
                  ad: ad('B', 'خصم ٢٥٪ على الاشتراك السنوي', 800, 380),
                  impressions: 380,
                  taps: 0,
                  firstAt: now.subtract(const Duration(days: 4)),
                  lastAt: now),
              AdPerformance(
                  ad: ad('C', 'جرّب الجيم يوم مجانًا', 500, 6),
                  impressions: 6,
                  taps: 0,
                  firstAt: now.subtract(const Duration(hours: 5)),
                  lastAt: now),
            ]);
          },
        );
      case 'map':
        return MapScreen(api: _api);
      case 'map-pins':
        // Harness fixtures: two providers with a pin, so the markers and the
        // card can be seen. A real account has none until a provider sets one.
        return FutureBuilder<void>(
          future: () async {
            // The owner may set a provider's place; a provider sets its own.
            await OwnerRecord().set('member@example.com');
            await _api.setActiveAccount('member@example.com',
                name: 'محمد');
            await _api.setProviderLocation(
                providerId: 'c-ahmed', lat: 30.0626, lng: 31.2497);
            await _api.setProviderLocation(
                providerId: 'n-sara', lat: 30.0131, lng: 31.2089);
          }(),
          builder: (_, snap) => snap.connectionState == ConnectionState.done
              ? MapScreen(api: _api)
              : const SizedBox.shrink(),
        );
      case 'exercise-library':
        return const ExerciseLibraryScreen();
      case 'exercise-detail-noimage':
        // The other half of the rule: an item with no picture draws no frame
        // and no credit, because a credit for an invisible picture is a line
        // about nothing.
        return _Await<WgerExercise>(
          future: WgerExercise.load().then((List<WgerExercise> all) =>
              all.firstWhere((WgerExercise e) => e.image == null)),
          builder: (WgerExercise e) => ExerciseDetailScreen(exercise: e),
        );
      case 'exercise-detail':
        return _Await<WgerExercise>(
          future: WgerExercise.load().then((List<WgerExercise> all) =>
              all.firstWhere((WgerExercise e) => e.video != null && e.image != null)),
          builder: (WgerExercise e) => ExerciseDetailScreen(exercise: e),
        );
      case 'exercise-door':
        // One door, with the pictures and the credit lines as a member sees
        // them. The door opens itself so the shot is the list, not the doors.
        return const _ExerciseDoorPreview();
      case 'training':
        // The tracking layer is premium; a preview stands in for a member who paid.
        _api.grant(Grant.premium);
        return WorkoutCategoriesScreen(api: _api);
      case 'workout':
        return WorkoutDetailScreen(api: _api, workoutId: 'w-push');
      case 'exercise':
        // The tracking layer is premium; a preview stands in for a member who paid.
        _api.grant(Grant.premium);
        return _Await<Workout>(
          future: _workout(),
          builder: (Workout workout) =>
              ExerciseTrackingScreen(api: _api, workout: workout),
        );
      case 'nutrition':
        return NutritionDashboardScreen(api: _api);
      case 'meals':
        return MealPlansScreen(api: _api);
      case 'food-log':
        return FoodLogScreen(api: _api);
      case 'member-sheets':
        return MemberSheetsScreen(api: _api);
      case 'plan-edit':
        return PlanEditScreen(
            api: _api, memberId: 'm-1', memberName: 'كريم فؤاد');
      case 'measurements':
        _api.grant(Grant.premium);
        return MeasurementsScreen(api: _api);
      case 'measurements-locked':
        _api.revoke(Grant.premium);
        return MeasurementsScreen(api: _api);
      case 'nutrition-plan':
        // Premium screen; a preview stands in for a member who paid.
        _api.grant(Grant.premium);
        return WeeklyPlanScreen(api: _api);
      case 'nutrition-plan-locked':
        _api.revoke(Grant.premium);
        return WeeklyPlanScreen(api: _api);
      case 'macros':
        // The tracking layer is premium; a preview stands in for a member who paid.
        _api.grant(Grant.premium);
        return MacroTrackingScreen(api: _api);
      case 'profile':
        return ProfileScreen(api: _api, onToggleTheme: _toggleTheme);
      case 'provider-new':
        // The dashboard an invited account opens: its own, and empty. It goes
        // through the real invite, so this is the same account an invited gym
        // would get.
        return FutureBuilder<ProviderInvite>(
          future: _api.inviteProvider(
      phone: '01012345678',
            name: 'عمرو الشاذلي',
            email: 'amr@pulsegym.app',
            kind: ProviderKind.gym,
            placement: 'المعادي',
          ),
          builder: (
            BuildContext context,
            AsyncSnapshot<ProviderInvite> snap,
          ) {
            final ProviderInvite? invite = snap.data;
            if (invite == null) {
              return const SizedBox.shrink();
            }
            return ProviderDashboardScreen(
              api: _api,
              providerId: invite.providerId,
              onSignOut: () {},
            );
          },
        );
      case 'provider-home':
        return ProviderDashboardScreen(
          api: _api,
          providerId: 'c-ahmed',
          onSignOut: () {},
        );
      case 'admin-invites':
        _api.inviteProvider(
      phone: '01012345678',
          name: 'عمرو الشاذلي',
          email: 'amr@pulsegym.app',
          kind: ProviderKind.coach,
          placement: 'المعادي',
        );
        return AdminDashboardScreen(api: _api);
      case 'settings-owner':
        // Signs up as the owner's address, the way he will, then opens settings
        // so the owner's own admin door is on screen.
        _auth.signUp(
          name: 'محمد سامح',
          email: 'owner@example.com',
          password: 'gymreach2026',
          city: 'القاهرة',
          area: 'المعادي',
        );
        return SettingsScreen(api: _api, onToggleTheme: _toggleTheme);
      case 'settings':
        return SettingsScreen(api: _api, onToggleTheme: _toggleTheme);
      case 'subscription':
        return SubscriptionScreen(api: _api);
      case 'visits':
        return VisitHistoryScreen(api: _api);
      case 'rating':
        return _Await<Visit>(
          future: _visit(),
          builder: (Visit visit) => RatingScreen(api: _api, visit: visit),
        );
      case 'progress-locked':
        _api.revoke(Grant.premium);
        return ProgressScreen(api: _api);
      case 'my-progress':
        // The «تقدّمي» tab with the bottom bar, so the five labels can be
        // looked at at 360 wide: that is where a long one clips.
        return Scaffold(
          backgroundColor: const NavyTokens().background,
          body: MyProgressScreen(api: _api),
          bottomNavigationBar: AppBottomNav(index: 1, onSelect: (int _) {}),
        );
      case 'progress':
        // The tracking layer is premium; a preview stands in for a member who paid.
        _api.grant(Grant.premium);
        return ProgressScreen(api: _api);
      case 'buttons':
        return const ButtonSheet();
      case 'icons':
        return const _IconSheet();
      default:
        return AppShell(
          api: _api,
          tab: _tab,
          onToggleTheme: _toggleTheme,
        );
    }
  }

  Future<Workout> _workout() => _api.workout('w-push');

  Future<Visit> _visit() async {
    final List<Visit> visits = await _api.visits('m-1');
    return visits.first;
  }

  Future<BookingDraft> _draft() async {
    final GymProfile profile = await _api.gymProfile('iron-house');
    final List<PlanOffer> offers = await _api.planOffers('iron-house');
    final PlanOffer offer = offers.firstWhere(
      (PlanOffer o) => o.plan.id == 'm',
    );
    final GymBranch branch = profile.branches.first;
    final DateTime now = DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day);
    return BookingDraft(
      gymId: profile.gym.id,
      gymName: profile.gym.name,
      branchId: branch.id,
      branchName: branch.name,
      planId: offer.plan.id,
      planName: offer.plan.name,
      planPeriod: offer.plan.durationLabel,
      startDate: start,
      endsAt: start.add(Duration(days: offer.plan.days)),
      amount: offer.price,
    );
  }

  Future<Booking> _booking() async {
    final BookingDraft draft = await _draft();
    return _api.createBooking(
      draft.toRequest(method: PaymentMethod.onlineCard, cardLast4: '4242'),
    );
  }
}

/// Renders [builder] once [future] resolves, so screens that normally receive
/// a loaded model can be previewed on their own.
class _Await<T> extends StatelessWidget {
  const _Await({required this.future, required this.builder});

  final Future<T> future;
  final Widget Function(T value) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (BuildContext context, AsyncSnapshot<T> snap) {
        final T? value = snap.data;
        if (value == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return builder(value);
      },
    );
  }
}

/// The icon sheet: every glyph in the set, large, on the page background. It
/// exists so the line weight and the corners can be judged at a glance.
class _IconSheet extends StatelessWidget {
  const _IconSheet();

  static const List<GymIconData> _all = <GymIconData>[
    GymIcons.home,
    GymIcons.card,
    GymIcons.ticket,
    GymIcons.person,
    GymIcons.search,
    GymIcons.filter,
    GymIcons.flame,
    GymIcons.clock,
    GymIcons.heart,
    GymIcons.settings,
    GymIcons.bell,
    GymIcons.dumbbell,
    GymIcons.star,
    GymIcons.pin,
    GymIcons.navigate,
    GymIcons.arrow,
    GymIcons.chevron,
    GymIcons.check,
    GymIcons.info,
    GymIcons.lock,
    GymIcons.qr,
    GymIcons.calendar,
    GymIcons.chart,
    GymIcons.nutrition,
    GymIcons.capsule,
    GymIcons.flask,
    GymIcons.steps,
    GymIcons.radio,
    GymIcons.radioOn,
    GymIcons.addPhoto,
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Wrap(
            spacing: AppSpace.xl,
            runSpacing: AppSpace.xl,
            children: _all.map((GymIconData icon) {
              return SizedBox(
                width: 84,
                child: Column(
                  children: <Widget>[
                    GymIcon(icon, size: 34, color: t.text),
                    const SizedBox(height: 8),
                    GymIcon(icon, size: 34, color: t.action, filled: true),
                    const SizedBox(height: 8),
                    Text(
                      icon.name,
                      textAlign: TextAlign.center,
                      style: AppText.caption(t, size: 10),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

/// Runs one data-layer call before the screen is built, so a state the member
/// reaches by tapping can be captured as a still.
class _Seed extends StatefulWidget {
  const _Seed({required this.seed, required this.builder});

  final Future<Object?> Function() seed;
  final Widget Function() builder;

  @override
  State<_Seed> createState() => _SeedState();
}

class _SeedState extends State<_Seed> {
  late final Future<Object?> _done = widget.seed();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Object?>(
      future: _done,
      builder: (BuildContext context, AsyncSnapshot<Object?> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        return widget.builder();
      },
    );
  }
}

/// The end-subscription sheet on its own, over a dim page, so its tone and the
/// order of its two actions can be judged without a tap. Preview only.
class _EndSheetPreview extends StatelessWidget {
  const _EndSheetPreview({required this.membership});

  final Membership membership;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.4)),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(AppRadius.lg),
                ),
              ),
              child: EndMembershipSheet(membership: membership),
            ),
          ),
        ],
      ),
    );
  }
}

/// A printed InBody report as the reader receives it: the clean case.
const String _inbodyClean = '''
InBody 570
Height 178.0 cm        Age 28
Body Weight            82.4 kg
Skeletal Muscle Mass   35.1 kg
Body Fat Mass          18.6 kg
Body Fat               22.6 %
Total Body Water       58.2 %
Visceral Fat Level     9
BMI                    26.0
''';

/// The same report photographed badly: a label with a range beside it, a
/// number on the line under its label, and one line the camera missed.
const String _inbodyShaky = '''
Body Weight            82.4 kg
Skeletal Muscle Mass
35.1 kg
Body Fat              22.6 %   10.0 ~ 20.0
''';

/// The chest door, opened, so a shot shows the list itself.
class _ExerciseDoorPreview extends StatelessWidget {
  const _ExerciseDoorPreview();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<WgerExercise>>(
        future: WgerExercise.load(),
        builder: (BuildContext context, AsyncSnapshot<List<WgerExercise>> snap) {
          final List<WgerExercise>? rows = snap.data;
          if (rows == null) {
            return const SizedBox.shrink();
          }
          final List<WgerExercise> chest = rows
              .where((WgerExercise e) => e.door == 'chest')
              .toList(growable: false);
          final AppTokens t = TokensScope.of(context);
          return ListView(
            children: <Widget>[
              ScreenHeader(
                  title: 'الصدر',
                  subtitle: countLabel(
                      chest.length, 'تمارين', 'تمرين', 'تمرينين')),
              for (final WgerExercise e in chest.take(6))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: ExerciseTile(exercise: e),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                    countLabel(chest.length, 'تمارين', 'تمرين', 'تمرينين'),
                    style: AppText.meta(t)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The mock, refusing only the gym list. Everything else behaves, so the screen
/// under test is the real screen and the only thing changed is the answer it
/// gets.
class _RefusingGymsApi extends MockApiClient {
  _RefusingGymsApi() : super(latency: Duration.zero);

  @override
  Future<List<Gym>> gyms({GymQuery query = const GymQuery()}) =>
      Future<List<Gym>>.error(StateError('الجيمات مش راجعة من السيرفر دلوقتي.'));
}

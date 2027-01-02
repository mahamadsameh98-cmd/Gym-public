import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/admin_dashboard.dart';
import '../models/provider_billing.dart';
import '../models/application_fields.dart';
import '../models/booking.dart';
import 'entitlements/entitlements.dart';
import '../models/gym_coupon.dart';
import '../models/broadcast.dart';
import '../models/branch_hours.dart';
import '../models/branch_edits.dart';
import '../models/chat.dart';
import '../models/community_group.dart';
import 'demo_flags.dart';
import 'community/community_source.dart';
import '../models/gym.dart';
import '../models/inbody.dart';
import '../models/member.dart';
import '../models/subscription_plan.dart';
import 'auth/auth_service.dart';
import 'member_store.dart';
import 'coach_media_store.dart';
import 'inbody/inbody_share_store.dart';
import 'gym_dash_tab_settings_store.dart';
import 'gym_entry_store.dart';
import 'member_goal_store.dart';
import 'nutrition_store.dart';
import 'provider_billing_store.dart';
import 'inbody/inbody_store.dart';
import 'provider_text_store.dart';
import '../models/ad.dart';
import '../util/arabic_search.dart';
import '../models/membership.dart';
import '../models/coach.dart';
import '../models/coach_post.dart';
import '../models/coach_session.dart';
import '../models/dashboard.dart';
import '../models/nearby.dart';
import '../models/nutrition.dart';
import '../util/format.dart';
import '../models/food_log.dart';
import '../models/measurements.dart';
import '../models/nutrition_plan.dart';
import '../models/nutrition_follow_up.dart';
import '../models/plan.dart';
import 'plans/gym_plans_source.dart';
import 'booking/bookings_source.dart';
import '../models/money.dart';
import '../models/platform_chat.dart';
import '../models/platform_settings.dart';
import '../models/platform_hit.dart';
import '../models/redemption_request.dart';
import '../models/provider_dashboard.dart';
import '../models/training.dart';
import '../models/expiring_member.dart';
import '../models/gym_entry.dart';
import '../models/gym_analytics.dart';
import '../models/gym_gallery.dart';
import '../models/gym_rating.dart';
import '../models/gym_dash_tab.dart';
import '../models/gym_share.dart';
import '../models/member_subscription.dart';
import '../models/gym_offer.dart';
import '../models/visit.dart';
import '../models/app_notice.dart';
import 'chat_cipher.dart';
import 'location/device_location.dart';
import 'notice_store.dart';
import 'notifications/notice_dispatcher.dart';
import 'referral_store.dart';
import 'gym_offer_store.dart';
import 'gym_rating_store.dart';
import 'platform_fees_store.dart';
import 'firestore_membership_reader.dart';
import 'training/firestore_gym_visit_store.dart';
import 'training/gym_visit_store.dart';
import 'subscription_store.dart';
import 'owner/owner_record.dart';
import 'branch_edits_store.dart';
import 'branch_grants_store.dart';
import 'branch_hours_store.dart';
import 'gym_amenities_store.dart';
import 'gym_gallery_store.dart';
import 'gym_prices_store.dart';
import 'provider_store.dart';
import 'api_client.dart';
import 'photo_store.dart';

/// In-memory stand-in for the backend.
///
/// It answers every [ApiClient] call with data shaped exactly like the real
/// payloads will be, so screens can be built and reviewed before a server
/// exists. No widget knows this class exists.
///
/// State that a real backend would keep (bookings the member makes) lives in
/// [_bookings] for the life of the process, so a booking made in the app shows
/// up in "حجوزاتي" straight away and is gone after a restart. That is the only
/// difference from a real backend, and it is deliberate.

/// Demo imagery, and only demo imagery.
///
/// These three files ship in `assets/demo/`, a folder the app never writes to:
/// a coach's own upload goes through the media store, and the moment one
/// exists it replaces the cover below. They are generic equipment with no
/// people in them, so nothing here can be mistaken for a real trainer or for a
/// member's result.
///
/// Pexels licence: free for commercial use, no attribution required. Sources:
///   cover  https://www.pexels.com/photo/dumbbells-in-close-up-photography-6389886/
///   before https://www.pexels.com/photo/black-dumbbells-with-5kg-labels-on-dark-background-37887280/
///   after  https://www.pexels.com/photo/barbell-dumbbells-triceps-rope-and-clamps-on-the-floor-at-the-gym-17093368/
const String demoCoverAsset = 'assets/demo/coach_cover.jpg';
const String demoBeforeAsset = 'assets/demo/coach_before.jpg';
const String demoAfterAsset = 'assets/demo/coach_after.jpg';

class MockApiClient implements ApiClient, GrantSource {
  @override
  bool get isDemoData => true;

  MockApiClient({
    Duration latency = const Duration(milliseconds: 220),
    OwnerRecord? ownerRecord,
    PhotoStore? photoStore,
    MemberStore? memberStore,
    CoachMediaStore? coachMedia,
    InBodyStore? inBodyStore,
    ProviderTextStore? providerTextStore,
    InBodyShareStore? inBodyShareStore,
    MemberGoalStore? memberGoalStore,
    GymDashTabSettingsStore? gymTabSettingsStore,
    GymEntryStore? gymEntryStore,
    GymRatingStore? gymRatingStore,
    SubscriptionStore? subscriptionStore,
    PlatformFeesStore? platformFeesStore,
    BranchEditsStore? branchEditsStore,
    NoticeDispatcher? notices,
    DeviceLocation? deviceLocation,
    GymPlansSource? plansSource,
    FirestoreMembershipReader? membershipReader,
    GymVisitStore? visitStore,
    BookingsSource? bookingsSource,
  })  : _latency = latency,
        _plansSource = plansSource,
        _membershipReader =
            membershipReader ?? FirestoreMembershipReader.tryForApp(),
        _visitStore = visitStore ?? FirestoreGymVisitStore.tryForApp(),
        _bookingsSource = bookingsSource,
        _ownerRecord = ownerRecord ?? OwnerRecord(),
        _deviceLocation = deviceLocation ?? const NoDeviceLocation(),
        _dispatcher = notices ?? NoticeDispatcher(),
        _photos = photoStore ?? PrefsPhotoStore(),
        _members = memberStore ?? PrefsMemberStore(),
        // Memory by default: a test or a preview must not wait on a device
        // store. app.dart hands the real one in.
        _coachMedia = coachMedia ?? MemoryCoachMediaStore(),
        _inBody = inBodyStore ?? MemoryInBodyStore(),
        _providerText = providerTextStore ?? MemoryProviderTextStore(),
        _inBodyShare = inBodyShareStore ?? MemoryInBodyShareStore(),
        _memberGoal = memberGoalStore ?? MemoryMemberGoalStore(),
        _gymTabs = gymTabSettingsStore ?? MemoryGymDashTabSettingsStore(),
        _gymEntries = gymEntryStore ?? MemoryGymEntryStore(),
        _gymRatings = gymRatingStore ?? MemoryGymRatingStore(),
        _subscriptions = subscriptionStore ?? MemorySubscriptionStore(),
        _fees = platformFeesStore ?? MemoryPlatformFeesStore(),
        _branchEdits = branchEditsStore ?? MemoryBranchEditsStore();

  /// Where a gym's plans come from. Null keeps the seeded offers, which is what
  /// a build with no database shows.
  final GymPlansSource? _plansSource;

  /// Where the member's membership is read from. Null keeps this phone's copy,
  /// which is what a build with no database shows.
  final FirestoreMembershipReader? _membershipReader;

  /// Where a check-in is written so it outlives this phone. Null keeps visits
  /// on the device, which is what a build with no database does.
  final GymVisitStore? _visitStore;

  /// Where the member's bookings are written and read. Null keeps them on the
  /// device, which is what a build with no database has.
  final BookingsSource? _bookingsSource;

  /// Whether the signed-in account is a super admin, as the session says.
  bool _superAdmin = false;

  @override
  void setSuperAdmin(bool value) => _superAdmin = value;

  @override
  void clearActiveAccount() {
    _superAdmin = false;
    _switchEpoch++;
    _activeEmail = null;
  }

  /// Who owns this device, for every admin gate below. The record, never the
  /// address: an address in a session file is a string anyone can write.
  final OwnerRecord _ownerRecord;

  Future<bool> _isOwner(String? email) async {
    if (_superAdmin) {
      // The server's role for this account. The device record is untouched.
      return true;
    }
    if (email == null) {
      return false;
    }
    return _ownerRecord.isOwner(email);
  }

  /// The owner-only operations. Every one of them asks this before it does
  /// anything: a screen that hides a button is a courtesy, not a gate, and the
  /// caller is not the guard.
  Future<void> _requireOwner(String message) async {
    if (!await _isOwner(_activeEmail)) {
      throw StateError(message);
    }
  }

  /// The community's documents: the server when there is one, this device
  /// otherwise. Both use the shape the published rules read, so the demo build
  /// and the real one are the same product.
  late final CommunityDocs _communityDocs =
      FirestoreCommunityDocs.tryForApp() ?? MemoryCommunityDocs();
  late final CommunityService _community =
      CommunityService(_communityDocs, communityAuthority, _communityEligible);

  /// Every community call is a call made by somebody: no account, no group.
  Future<T> _asCommunity<T>(Future<T> Function(GroupAuthority who) run) async {
    final GroupAuthority? who = await communityAuthority();
    if (who == null) {
      throw const GroupNotice('سجّل دخول الأول.');
    }
    return run(who);
  }
  final Map<String, Set<Grant>> _grantsByAccount = <String, Set<Grant>>{};

  @override
  Future<GroupAuthority?> communityAuthority() async {
    final email = _activeEmail;
    if (email == null) return null;
    final member = _member;
    final bool owner = await _isOwner(email);
    final invite = await providerFor(email);
    if (_activeEmail != email) return null;
    final suspended = invite != null &&
        _managedProviders.any((p) => p.id == invite.providerId && !p.active);
    final scope = suspended || invite == null
        ? null
        : switch (invite.kind) {
            ProviderKind.gym => CommunityScope.gym,
            ProviderKind.coach => CommunityScope.coach,
            ProviderKind.nutritionist => null,
            ProviderKind.supplements => null,
          };
    return GroupAuthority(
        memberId: member.id,
        name: member.name,
        owner: owner,
        premium: owner || _grants.contains(Grant.premium),
        providerId: invite?.providerId ?? '',
        providerScope: scope,
        allowedScopeIds: switch (scope) {
          CommunityScope.gym => _gyms.map((g) => g.id).toSet(),
          CommunityScope.coach => {invite!.providerId},
          _ => <String>{}
        });
  }

  Future<bool> _communityEligible(
      CommunityScope scope, String id, String memberId) async {
    final now = DateTime.now();
    return switch (scope) {
      CommunityScope.platform => true,
      CommunityScope.gym => _bookings.any((b) =>
          b.gymId == id &&
          b.memberId == memberId &&
          b.status == BookingStatus.confirmed &&
          !b.startDate.isAfter(now) &&
          !b.endsOn.isBefore(DateTime(now.year, now.month, now.day))),
      // A coach's community is open: a member joins it from the coach's page,
      // with no session and nothing to confirm. The membership is the
      // relationship, and it is the only thing that establishes one now that
      // appointments are gone.
      CommunityScope.coach => true,
    };
  }

  @override
  Future<List<CommunityGroup>> communityGroups({String search = ''}) =>
      _asCommunity((GroupAuthority who) => _community.list(who, search: search));

  @override
  Future<CommunityList> communityGroupsWithState({String search = ''}) =>
      _asCommunity((GroupAuthority who) =>
          _community.listWithState(who, search: search));
  @override
  Future<String?> communityCreationScope() =>
      _asCommunity(_community.creationScope);
  @override
  Future<bool> canCreateCommunityGroup() =>
      _asCommunity(_community.canCreate);
  @override
  Future<void> grantCommunityCreation(
      String providerId, String? scopeId) async {
    final invite =
        _invites.where((i) => i.providerId == providerId).firstOrNull;
    if (scopeId != null &&
        (invite == null ||
            invite.kind == ProviderKind.nutritionist ||
            (invite.kind == ProviderKind.coach &&
                scopeId != invite.providerId) ||
            (invite.kind == ProviderKind.gym &&
                !_gyms.any((g) => g.id == scopeId))))
      throw const GroupNotice('اختار مقدم خدمة معتمد ونطاق صحيح.');
    await _asCommunity(
        (GroupAuthority who) => _community.grant(who, providerId, scopeId));
  }

  @override
  Future<String> createCommunityGroup(
          String name, String icon, CommunityScope scope, String scopeId) =>
      _asCommunity((GroupAuthority who) =>
          _community.create(who, name, icon, scope, scopeId));
  @override
  Future<void> editCommunityGroup(String id, String name, String icon) =>
      _asCommunity(
          (GroupAuthority who) => _community.edit(who, id, name, icon));
  @override
  Future<void> suspendCommunityGroup(String id, bool suspend) async {
    await _requireOwner('إيقاف جروب لصاحب المنصة بس.');
    return _asCommunity(
        (GroupAuthority who) => _community.suspend(who, id, suspend));
  }
  @override
  Future<void> requestCommunityJoin(String id) =>
      _asCommunity((GroupAuthority who) => _community.request(who, id));
  @override
  Future<List<GroupApplicant>> communityApplicants(String id) =>
      _asCommunity((GroupAuthority who) => _community.applicants(who, id));
  @override
  Future<void> decideCommunityJoin(String id, String memberId, bool approve) =>
      _asCommunity((GroupAuthority who) =>
          _community.decide(who, id, memberId, approve));
  @override
  Future<void> setCommunityModerator(String id, String? memberId) =>
      _asCommunity(
          (GroupAuthority who) => _community.moderator(who, id, memberId));

  final NoticeStore _noticeStore = NoticeStore();
  final StreamController<String> _noticeChanges =
      StreamController<String>.broadcast();

  @override
  Stream<String> get noticeChanges => _noticeChanges.stream;

  @override
  Future<List<AppNotice>> notices(NoticeScope scope) async {
    if (scope.role == NoticeRole.member && scope.id != _member.id) {
      return <AppNotice>[];
    }
    await _deriveNotices(scope);
    return _noticeStore.list(scope);
  }

  Future<void> _deriveNotices(NoticeScope scope) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cutoff = today.add(const Duration(days: 7));
    if (scope.role == NoticeRole.member || scope.role == NoticeRole.gym) {
      for (final b in _bookings) {
        if (b.status != BookingStatus.confirmed ||
            b.startDate.isAfter(now) ||
            b.endsOn.isBefore(today) ||
            b.endsOn.isAfter(cutoff) ||
            (scope.role == NoticeRole.member
                ? b.memberId != scope.id
                : b.gymId != scope.id)) continue;
        final who = scope.role == NoticeRole.member ? b.gymName : b.memberName;
        await _notice(
            scope,
            'expiry:${b.id}:${b.endsOn.toIso8601String()}',
            'اشتراك هينتهي قريب',
            '$who · ${b.planName} · آخر يوم ${fullDate(b.endsOn)}',
            now,
            signal: false);
      }
    }
    if (scope.role == NoticeRole.admin || scope.role == NoticeRole.gym) {
      for (final ad in _ads) {
        if (!ad.isLiveAt(now) ||
            ad.endsAt.isAfter(now.add(const Duration(days: 7))) ||
            (scope.role == NoticeRole.gym && ad.gymId != scope.id)) continue;
        await _notice(
            scope,
            'ad-expiry:${ad.id}:${ad.endsAt.toIso8601String()}',
            'إعلان هينتهي قريب',
            '${ad.gymName} · ${ad.headline} · آخر يوم ${fullDate(ad.lastDay)}',
            now,
            signal: false);
      }
    }
  }

  @override
  Future<AppNotice> sendOfferToExpiringMember({
    required String gymId,
    required String memberId,
  }) async {
    if (!await _grantOn(gymId, 'expiring')) {
      throw const ProfileFailure(
          'الإدارة لسه ما فتحتش متابعة اللي قرب يخلص للجيم ده.');
    }
    final List<ExpiringMember> rows = await expiringMembers(gymId);
    if (!rows.any((ExpiringMember m) => m.id == memberId)) {
      throw const ProfileFailure(
          'العضو ده مش من اللي اشتراكهم قرب يخلص، فمفيش عرض يتبعتله.');
    }
    await providerOffers(gymId);
    GymOffer? live;
    final DateTime now = DateTime.now();
    for (final GymOffer o in _offerCache[gymId] ?? const <GymOffer>[]) {
      if (!o.isExpiredAt(now) && o.priceAfter > 0) {
        live = o;
        break;
      }
    }
    if (live == null) {
      throw const ProfileFailure(
          'اكتب عرض ساري الأول. مفيش عرض حالي تبعته للعضو.');
    }
    final GymOffer offer = live;
    final String gymName = (await gym(gymId))?.name ?? 'الجيم';
    final String price = offer.priceBefore > offer.priceAfter
        ? '${egp(offer.priceAfter)} بدل ${egp(offer.priceBefore)}'
        : egp(offer.priceAfter);
    final AppNotice notice = AppNotice(
      id: 'offer:${offer.id}:$memberId',
      title: 'عرض من $gymName',
      body: '${offer.title} · $price · افتح صفحة الجيم واشترك بالسعر ده '
          'قبل ${fullDate(offer.endsAt ?? now)}.',
      at: now,
      gymId: gymId,
    );
    await _noticeStore.add(NoticeScope(NoticeRole.member, memberId), notice);
    _noticeChanges.add(NoticeScope(NoticeRole.member, memberId).key);
    // The inbox row is the record; the dispatcher is the alert on the device.
    await _dispatcher.dispatch(notice);
    return _respond<AppNotice>(notice);
  }

  @override
  Future<void> markNoticeRead(NoticeScope scope, String id) async {
    if (scope.role == NoticeRole.member && scope.id != _member.id) return;
    await _noticeStore.markRead(scope, id);
    _noticeChanges.add(scope.key);
  }

  Future<void> _notice(
      NoticeScope scope, String id, String title, String body, DateTime at,
      {bool signal = true}) async {
    // An inbox write must not make a completed booking look failed or retry it.
    try {
      await _noticeStore.add(
          scope, AppNotice(id: id, title: title, body: body, at: at));
      if (signal) _noticeChanges.add(scope.key);
    } on Exception {
      // Device storage can fail. Source booking/session records remain authoritative.
    }
  }

  Future<void> _bookingNotice(Booking booking, {required bool canceled}) async {
    final title = canceled ? 'الاشتراك اتلغى' : 'الاشتراك اتأكد';
    final id = 'booking:${booking.id}:${booking.status.name}';
    final at = canceled ? DateTime.now() : booking.createdAt;
    await Future.wait(<Future<void>>[
      _notice(NoticeScope(NoticeRole.member, booking.memberId), id, title,
          '${booking.gymName} · ${booking.planName} · ${booking.code}', at),
      _notice(NoticeScope(NoticeRole.gym, booking.gymId), id, title,
          '${booking.memberName} · ${booking.planName} · ${booking.code}', at),
    ]);
  }

  final CoachMediaStore _coachMedia;

  /// The member's confirmed weigh-ins. Memory by default, as with the coach
  /// media: app.dart hands in the device store.
  final InBodyStore _inBody;

  /// The words a provider set on his own page, read by his page and by every
  /// member who opens it.
  final ProviderTextStore _providerText;

  /// Who the member wants his readings to reach. Memory by default.
  final InBodyShareStore _inBodyShare;

  /// His own targets for weight and muscle.
  final MemberGoalStore _memberGoal;

  /// The platform's tab settings per gym.
  final GymDashTabSettingsStore _gymTabs;

  /// The door's log. Empty until the Scan tab writes to it.
  final GymEntryStore _gymEntries;

  /// The same records, kept in memory so a page build does not have to await
  /// storage. Filled by [providerText] and by every write.
  final Map<String, ProviderText> _providerTextSync =
      <String, ProviderText>{};

  final Duration _latency;

  /// Where each account's member record lives. One member per account, not one
  /// member for the whole app.
  final MemberStore _members;

  /// The account whose record is loaded. Null in previews and tests, which use
  /// the seeded member and never touch the store.
  String? _activeEmail;
  int _switchEpoch = 0;

  /// Switches the member record to the account that just signed in, creating a
  /// fresh one (no gym, nothing borrowed from the demo) the first time.
  Future<void> setActiveAccount(
    String email, {
    String? name,
    String? city,
    String? area,
  }) async {
    final epoch = ++_switchEpoch;
    final String key = canonicalEmail(email);
    final Member? stored = await _members.read(key);
    if (epoch != _switchEpoch) return;
    if (stored != null) {
      // A record made before the name was known carries the first part of the
      // address as its name, because that was all there was. The name he typed
      // is the one the app greets him with, so it is written over that
      // placeholder, and never over a name he chose himself.
      final String given = (name ?? '').trim();
      final String placeholder = canonicalEmail(key.split('@').first);
      final String current = stored.name.trim();
      final bool stillPlaceholder = current.isEmpty ||
          canonicalEmail(current) == placeholder;
      if (given.isNotEmpty && stillPlaceholder && given != current) {
        _member = stored.copyWith(name: given);
        await _members.write(key, _member);
        return;
      }
      if (_activeEmail == key) {
        return;
      }
      _activeEmail = key;
      _member = await _withOwnCode(stored, key);
      return;
    }
    _activeEmail = key;
    _member = await _freshMemberFree(key, name, city: city, area: area);
    await _members.write(key, _member);
  }

  @override
  Future<Member> updateProfile({String? name, String? phone}) async {
    final String? nextName = name?.trim();
    if (nextName != null && nextName.isEmpty) {
      throw const ProfileFailure('الاسم مش ينفع يبقى فاضي');
    }
    String? nextPhone;
    if (phone != null) {
      final String digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isNotEmpty && (digits.length < 10 || digits.length > 13)) {
        throw const ProfileFailure('اكتب رقم موبايل صحيح');
      }
      nextPhone = digits.isEmpty ? '' : phone.trim();
    }
    _member = _member.copyWith(name: nextName, phone: nextPhone);
    await _saveMember();
    return _member;
  }

  @override
  Future<Member> setMemberArea({
    required String city,
    required String area,
  }) async {
    _member = _member.copyWith(city: city.trim(), area: area.trim());
    await _saveMember();
    return _member;
  }

  /// A new member owns nothing yet: no gym, no visits, and a name of his own.
  /// A new record whose code no other account on this device already holds.
  ///
  /// The serial comes from the address, which is fine until two addresses land
  /// on the same four digits. Then it walks forward to the first free one, so
  /// the code stays the same shape and stops being ambiguous at the desk.
  Future<Member> _freshMemberFree(
    String email,
    String? name, {
    String? city,
    String? area,
  }) async {
    final Member base = _freshMember(email, name, city: city, area: area);
    final List<Member> onDevice = await _members.membersOnDevice();
    final Set<String> taken = <String>{
      for (final Member m in onDevice) m.memberCode,
    };
    if (!taken.contains(base.memberCode)) {
      return base;
    }
    final int start = int.tryParse(base.memberCode.split('-')[1]) ?? 1000;
    for (int step = 1; step < 9000; step++) {
      final int serial = 1000 + ((start - 1000 + step) % 9000);
      final String code = 'GR-$serial-01';
      if (!taken.contains(code)) {
        return base.copyWith(memberCode: code);
      }
    }
    // Every serial on the device is used: impossible short of 9000 accounts,
    // and a code that is merely duplicated beats a screen that will not open.
    return base;
  }

  Member _freshMember(
    String email,
    String? name, {
    String? city,
    String? area,
  }) {
    final int serial = email.hashCode.abs() % 9000 + 1000;
    final String given = (name ?? '').trim();
    return Member(
      id: 'm-${email.hashCode.abs()}',
      // The name he typed at sign up. The email prefix is the last resort, for
      // an account made by something that never asked for a name.
      name: given.isEmpty ? email.split('@').first : given,
      memberCode: 'GR-$serial-01',
      homeGymId: '',
      joinedAt: DateTime.now(),
      // What he typed at sign up. Empty is a real state: home asks him for it
      // instead of printing a neighbourhood he never chose.
      city: (city ?? '').trim(),
      area: (area ?? '').trim(),
    );
  }

  /// Gives a record a code no other account on the device holds, if it lost
  /// that fight before the codes were made unique.
  Future<Member> _withOwnCode(Member stored, String key) async {
    final List<Member> onDevice = await _members.membersOnDevice();
    final bool clashes = onDevice.any((Member m) =>
        m.id != stored.id && m.memberCode == stored.memberCode);
    if (!clashes) {
      return stored;
    }
    final Set<String> taken = <String>{
      for (final Member m in onDevice)
        if (m.id != stored.id) m.memberCode,
    };
    final int start = int.tryParse(stored.memberCode.split('-')[1]) ?? 1000;
    for (int step = 1; step < 9000; step++) {
      final int serial = 1000 + ((start - 1000 + step) % 9000);
      final String code = 'GR-$serial-01';
      if (!taken.contains(code)) {
        final Member fixed = stored.copyWith(memberCode: code);
        await _members.write(key, fixed);
        return fixed;
      }
    }
    return stored;
  }

  Future<void> _saveMember() async {
    final String? email = _activeEmail;
    if (email == null) {
      return;
    }
    await _members.write(email, _member);
  }

  /// Where the profile photo is kept until there is a backend to hold it.
  final PhotoStore _photos;

  static const String _area = 'المعادي';
  static const String _city = 'القاهرة';

  Future<T> _respond<T>(T value) {
    // Zero latency means zero: a timer, even a zero one, only fires when the
    // clock moves, which deadlocks a widget test that awaits it before pumping.
    if (_latency == Duration.zero) {
      return Future<T>.value(value);
    }
    return Future<T>.delayed(_latency, () => value);
  }

  static final List<Gym> _gyms = <Gym>[
    const Gym(
      id: 'iron-house',
      name: 'أيرون هاوس',
      specialties: 'حديد · كارديو · كروس فيت',
      rating: 4.9,
      reviews: 521,
      distanceKm: 5.1,
      dayPrice: 250,
      monthPrice: 2000,
      hasTrainer: true,
      capacity: 90,
      insideNow: 61,
    ),
    const Gym(
      id: 'elite-gym',
      name: 'جيم النخبة',
      specialties: 'كارديو · أثقال · ساونا',
      rating: 4.8,
      reviews: 312,
      distanceKm: 1.2,
      dayPrice: 150,
      monthPrice: 1200,
      badge: GymBadge.paid,
      hasTrainer: true,
      capacity: 60,
      insideNow: 22,
    ),
    const Gym(
      id: 'body-lab',
      name: 'بادي لاب',
      specialties: 'حديد · كروس فيت · كوتش',
      badge: GymBadge.isNew,
      rating: 4.6,
      reviews: 188,
      distanceKm: 3.4,
      dayPrice: 120,
      monthPrice: 950,
      hasTrainer: true,
      capacity: 50,
      insideNow: 41,
    ),
    const Gym(
      id: 'fit-zone',
      name: 'فيت زون',
      specialties: 'نسائي · كارديو · زومبا',
      rating: 4.4,
      reviews: 96,
      distanceKm: 4.0,
      dayPrice: 100,
      monthPrice: 800,
      badge: GymBadge.none,
      womenOnly: true,
      capacity: 40,
      insideNow: 9,
    ),
    const Gym(
      id: 'gym-24',
      name: 'جيم 24',
      specialties: '24 ساعة · حديد · كارديو',
      rating: 4.7,
      reviews: 240,
      distanceKm: 7.2,
      dayPrice: 180,
      monthPrice: 1400,
      badge: GymBadge.none,
      hasTrainer: true,
      capacity: 120,
      insideNow: 38,
    ),
  ];

  static const List<Plan> _plans = <Plan>[
    Plan(
      id: 'd',
      name: 'يومي',
      durationLabel: 'يوم واحد',
      period: PlanPeriod.daily,
      includes: <String>['دخول يوم واحد', 'كل الأجهزة', 'خزانة'],
    ),
    Plan(
      id: 'hm',
      name: 'نص شهري',
      durationLabel: '15 يوم',
      period: PlanPeriod.halfMonth,
      includes: <String>['15 يوم', 'كل الكلاسات', 'خزانة'],
    ),
    Plan(
      id: 'm',
      name: 'شهري',
      durationLabel: '30 يوم',
      period: PlanPeriod.monthly,
      includesTrainer: true,
      includes: <String>['30 يوم', 'كل الكلاسات', 'مدرب متاح', 'خزانة'],
    ),
    Plan(
      id: 'y',
      name: 'سنوي',
      durationLabel: '12 شهر',
      period: PlanPeriod.yearly,
      includesTrainer: true,
      includes: <String>[
        '12 شهر',
        'كل الكلاسات',
        'مدرب متاح',
        'تجميد 30 يوم',
      ],
    ),
  ];

  /// Branches per gym. The first branch of each gym is the one the home card
  /// describes.
  static final Map<String, List<GymBranch>> _branches =
      <String, List<GymBranch>>{
    'iron-house': <GymBranch>[
      const GymBranch(
        id: 'iron-zamalek',
        name: 'فرع الزمالك',
        address: '26 شارع البرازيل، الزمالك',
        area: 'الزمالك',
        lat: 30.0606,
        lng: 31.2197,
        distanceKm: 5.1,
        opensAt: '6 ص',
        closesAt: '12 م',
        capacity: 90,
        insideNow: 61,
        phone: '02 2735 1144',
      ),
      const GymBranch(
        id: 'iron-maadi',
        name: 'فرع المعادي',
        address: '12 شارع 9، المعادي',
        area: 'المعادي',
        lat: 29.9603,
        lng: 31.2569,
        distanceKm: 2.4,
        opensAt: '7 ص',
        closesAt: '11 م',
        capacity: 70,
        insideNow: 22,
        phone: '02 2526 8811',
      ),
    ],
    'elite-gym': <GymBranch>[
      const GymBranch(
        id: 'elite-maadi',
        name: 'فرع المعادي',
        address: '8 شارع 216، دجلة',
        area: 'المعادي',
        lat: 29.9603,
        lng: 31.2569,
        distanceKm: 1.2,
        opensAt: '6 ص',
        closesAt: '1 ص',
        capacity: 60,
        insideNow: 22,
        phone: '02 2520 3344',
      ),
    ],
    'body-lab': <GymBranch>[
      const GymBranch(
        id: 'lab-nasr',
        name: 'فرع مدينة نصر',
        address: '44 شارع عباس العقاد، مدينة نصر',
        area: 'مدينة نصر',
        lat: 30.0511,
        lng: 31.3656,
        distanceKm: 3.4,
        opensAt: '8 ص',
        closesAt: '12 م',
        capacity: 50,
        insideNow: 41,
        phone: '02 2401 5566',
      ),
      const GymBranch(
        id: 'lab-heliopolis',
        name: 'فرع مصر الجديدة',
        address: '3 شارع الحجاز، مصر الجديدة',
        area: 'مصر الجديدة',
        lat: 30.091,
        lng: 31.3399,
        distanceKm: 6.8,
        opensAt: '8 ص',
        closesAt: '11 م',
        capacity: 40,
        insideNow: 12,
        phone: '02 2639 7722',
      ),
    ],
    'fit-zone': <GymBranch>[
      const GymBranch(
        id: 'fit-mohandessin',
        name: 'فرع المهندسين',
        address: '15 شارع جامعة الدول، المهندسين',
        area: 'المهندسين',
        lat: 30.0561,
        lng: 31.1999,
        distanceKm: 4.0,
        opensAt: '9 ص',
        closesAt: '10 م',
        capacity: 40,
        insideNow: 9,
        phone: '02 3345 9900',
      ),
    ],
    'gym-24': <GymBranch>[
      const GymBranch(
        id: 'g24-dokki',
        name: 'فرع الدقي',
        address: '7 شارع التحرير، الدقي',
        area: 'الدقي',
        lat: 30.0384,
        lng: 31.2116,
        distanceKm: 7.2,
        opensAt: '24 ساعة',
        closesAt: '24 ساعة',
        capacity: 120,
        insideNow: 38,
        phone: '02 3748 2211',
      ),
    ],
  };

  static const List<Amenity> _defaultAmenities = <Amenity>[
    Amenity(id: 'weights', label: 'أثقال حرة'),
    Amenity(id: 'cardio', label: 'كارديو'),
    Amenity(id: 'classes', label: 'كلاسات'),
    Amenity(id: 'trainer', label: 'مدربين'),
    Amenity(id: 'locker', label: 'خزائن'),
    Amenity(id: 'shower', label: 'دُش'),
    Amenity(id: 'wifi', label: 'واي فاي'),
    Amenity(id: 'parking', label: 'باركنج'),
  ];

  /// Gyms that run no classes at all: the app must let a member subscribe
  /// there without offering or requiring a class.
  static const Set<String> _noClassGyms = <String>{'gym-24'};

  static const Map<String, List<String>> _extraAmenities =
      <String, List<String>>{
    'iron-house': <String>['sauna', 'pool', 'cafe'],
    'elite-gym': <String>['sauna', 'cafe'],
    'body-lab': <String>['crossfit'],
    'fit-zone': <String>['women', 'zumba'],
    'gym-24': <String>['open24'],
  };

  static const Map<String, String> _amenityLabels = <String, String>{
    'sauna': 'ساونا',
    'pool': 'حمام سباحة',
    'cafe': 'كافيه',
    'crossfit': 'كروس فيت',
    'women': 'نسائي فقط',
    'zumba': 'زومبا',
    'open24': '24 ساعة',
  };

  static const List<PromoBanner> _banners = <PromoBanner>[
    PromoBanner(
      id: 'b1',
      kicker: 'إعلان مدفوع · IRON HOUSE',
      title: 'الاشتراك الشهري في أيرون هاوس',
      subtitle: 'شوف الخطط والأسعار في الزمالك',
      cta: 'شوف الجيم',
      owner: OfferOwner.gym,
      ownerId: 'iron-house',
    ),
    PromoBanner(
      id: 'b2',
      kicker: 'إعلان مدفوع · بادي لاب',
      title: 'أول حصة مجانًا',
      subtitle: 'مدينة نصر · للتجربة قبل الاشتراك',
      cta: 'جرّب حصة مجانًا',
      owner: OfferOwner.gym,
      ownerId: 'body-lab',
    ),
    PromoBanner(
      id: 'b3',
      kicker: 'إعلان مدفوع · سارة منير',
      title: 'خطة تغذية شهر كامل',
      subtitle: 'متابعة أسبوعية مع أخصائي تغذية',
      cta: 'شوف الأخصائي',
      owner: OfferOwner.nutritionist,
      ownerId: 'n-sara',
    ),
  ];

  /// The platform's own cards for the member's home. Every one is
  /// [OfferOwner.platform]: this row is not for sale to a gym, a coach or a
  /// supplement company, and a provider's own page is where its ads live.
  static const List<Offer> _offers = <Offer>[
    Offer(
      id: 'o1',
      badge: 'من المنصة',
      title: 'أسبوع مجاني',
      subtitle: 'لأول 20 مشترك · القاهرة',
      owner: OfferOwner.platform,
      ownerId: 'platform',
    ),
    Offer(
      id: 'o2',
      badge: 'من المنصة',
      title: 'تقييمك بيفرق',
      subtitle: 'قيّم آخر جيم زرته وساعد غيرك',
      owner: OfferOwner.platform,
      ownerId: 'platform',
    ),
    Offer(
      id: 'o3',
      badge: 'من المنصة',
      title: 'جرّب مدرب',
      subtitle: 'حصة تعريفية مع مدرب معتمد',
      owner: OfferOwner.platform,
      ownerId: 'platform',
    ),
  ];

  Member _member = Member(
    id: 'GR-4821-77',
    // A demo member, not the owner: the app ships screens that greet whoever
    // is signed in, and the seed data must not put a real person's name on
    // them, nor a name that reads as the coach paying himself.
    name: 'طارق سليم',
    memberCode: 'GR-4821-77',
    homeGymId: 'iron-house',
    // The demo member is on a monthly plan that ends this month, so his join
    // date is the first of this month: fourteen months on a monthly membership
    // reads as stale seed data, and it is the kind of number a member checks.
    joinedAt: DateTime(DateTime.now().year, DateTime.now().month, 1),
    phone: '+201012345678',
    visitsThisMonth: 6,
    lastVisitAt: DateTime.now().subtract(const Duration(hours: 4)),
  );

  /// Bookings made in this session, plus two seeded past ones so "حجوزاتي"
  /// is not empty on a fresh install.
  final List<Booking> _bookings = <Booking>[
    Booking(
      id: 'BK-1001',
      code: 'GR-4821-31',
      memberId: 'GR-4821-77',
      memberName: 'طارق سليم',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      branchId: 'iron-zamalek',
      branchName: 'فرع الزمالك',
      planId: 'm',
      planName: 'شهري',
      startDate: DateTime.now().subtract(const Duration(days: 25)),
      endsAt: DateTime.now().add(const Duration(days: 5)),
      amount: 2000,
      paymentMethod: PaymentMethod.onlineCard,
      status: BookingStatus.confirmed,
      createdAt: DateTime.now().subtract(const Duration(days: 25)),
      cardLast4: '4242',
    ),
    Booking(
      id: 'BK-1000',
      code: 'GR-4821-04',
      memberId: 'GR-4821-77',
      memberName: 'طارق سليم',
      gymId: 'body-lab',
      gymName: 'بادي لاب',
      branchId: 'lab-nasr',
      branchName: 'فرع مدينة نصر',
      planId: 'hm',
      planName: 'نص شهري',
      startDate: DateTime.now().subtract(const Duration(days: 80)),
      endsAt: DateTime.now().subtract(const Duration(days: 65)),
      amount: 570,
      paymentMethod: PaymentMethod.atGym,
      status: BookingStatus.completed,
      createdAt: DateTime.now().subtract(const Duration(days: 80)),
    ),
  ];

  @override
  Future<HomeFeed> homeFeed({GymQuery query = const GymQuery()}) async {
    await _loadProviderState();
    final List<Gym> visible = _applyQuery(_gyms, query);
    // The same field finds people too: a trainer or a nutritionist by name, by
    // what they do, or by where they work.
    final String term = query.search.trim();
    final List<Coach> people = term.isEmpty
        ? const <Coach>[]
        : _memberFacingCoaches
            .where((Coach c) =>
                arabicMatches(c.name, term) ||
                arabicMatches(c.headline, term) ||
                arabicMatches(c.area, term) ||
                arabicMatches(c.specialty.label, term) ||
                arabicMatches(c.specialty.plural, term))
            .toList();
    final Membership? membership = await this.membership(_member.id);
    // What a provider wrote in its own dashboard reaches the member here. A
    // finished offer stays in the provider's list but is not shown to members.
    // A gym's offers live on the device, written in the gym's own session. The
    // member's session has to read them or an offer written yesterday would be
    // invisible today.
    // Read together and bounded: a store that cannot answer must not hold the
    // member's feed, and the offers that miss this read arrive on the next one.
    await Future.wait<void>(<Future<void>>[
      for (final Gym g in _gyms)
        if (!_offerCache.containsKey(g.id))
          _gymOfferStore
              .read(g.id)
              .timeout(const Duration(milliseconds: 300))
              .then<void>(
                (List<GymOffer> rows) => _offerCache[g.id] = rows,
                onError: (Object _) => _offerCache[g.id] = const <GymOffer>[],
              ),
    ]);
    final List<Offer> liveOffers = <Offer>[
      for (final Gym g in _gyms)
        for (final GymOffer o in _offerCache[g.id] ?? const <GymOffer>[])
          if (!o.isExpiredAt(DateTime.now()))
            Offer(
              id: o.id,
              badge: o.priceBefore > 0 && o.priceAfter > 0
                  ? 'وفّر ${o.priceBefore - o.priceAfter} ج.م'
                  : 'عرض من ${g.name}',
              title: o.title,
              // The gym's name rides on the card: an offer without it leaves
              // the member unable to tell whose offer he is looking at.
              subtitle:
                  o.subtitle.isEmpty ? g.name : '${o.subtitle} · ${g.name}',
              owner: OfferOwner.gym,
              ownerId: g.id,
            ),
    ];
    return _respond(
      HomeFeed(
        areaLabel: _member.area,
        cityLabel: _member.city,
        gyms: visible,
        // Every gym we can measure a distance to, before any filter runs.
        nearbyCount: _gyms.length,
        banners: _homeBanners,
        // The home carousel is the platform's inventory: a gym's, a coach's or
        // a nutritionist's offer never lands here. Their own pages carry their
        // own ads, and their offers ride on their own page and plans.
        searchCoaches: people,
        offers: <Offer>[
          for (final Offer o in _offers)
            if (o.owner == OfferOwner.platform) o,
        ],
        member: Member(
          id: _member.id,
          name: _member.name,
          memberCode: _member.memberCode,
          homeGymId: _member.homeGymId,
          joinedAt: _member.joinedAt,
          phone: _member.phone,
          area: _member.area,
          city: _member.city,
          visitsThisMonth: _visitsThisMonth(),
          lastVisitAt: _member.lastVisitAt,
        ),
        membership: membership,
        recentVisit: _latestVisit(),
      ),
    );
  }

  @override
  Future<List<Gym>> gyms({GymQuery query = const GymQuery()}) async {
    List<Gym> source = _applyQuery(_gyms, query);
    if (query.amenityIds.isNotEmpty) {
      // Facilities live on the gym's own record, not on the tile, so this pass
      // reads them per gym. Every facility he picked, not any of them: a gym
      // with a pool answering a request for a pool and a sauna is a wrong
      // answer that looks right.
      final List<Gym> kept = <Gym>[];
      for (final Gym g in source) {
        final List<String> ids = await _amenityIds(g.id);
        if (query.amenityIds.every(ids.contains)) {
          kept.add(g);
        }
      }
      source = kept;
    }
    final List<Gym> rows = <Gym>[
      for (final Gym g in source) await _gymWithOwnPrices(g),
    ];
    return _respond(rows);
  }

  @override
  Future<Gym?> gym(String gymId) async {
    for (final Gym g in _gyms) {
      if (g.id == gymId) {
        return _respond<Gym?>(await _gymWithOwnPrices(g));
      }
    }
    return _respond<Gym?>(null);
  }

  @override
  Future<GymPrices> gymPrices(String gymId) async {
    final Gym? gym = await this.gym(gymId);
    if (gym == null) {
      return _respond<GymPrices>(const GymPrices(dayPrice: 0, monthPrice: 0));
    }
    return _respond<GymPrices>(
        GymPrices(dayPrice: gym.dayPrice, monthPrice: gym.monthPrice));
  }

  @override
  Future<GymPrices> setGymPrices({
    required String gymId,
    required int dayPrice,
    required int monthPrice,
  }) async {
    if (!await _grantOn(gymId, 'prices')) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش خانة الأسعار للجيم ده.');
    }
    if (dayPrice <= 0 && monthPrice <= 0) {
      throw const ProfileFailure(
          'اكتب سعر اليوم أو سعر الشهر، واحد منهم على الأقل.');
    }
    if (dayPrice < 0 || monthPrice < 0) {
      throw const ProfileFailure('السعر ما ينفعش يبقى بالسالب.');
    }
    final GymPrices prices =
        GymPrices(dayPrice: dayPrice, monthPrice: monthPrice);
    await _pricesStore.write(gymId, prices);
    _priceCache[gymId] = prices;
    return _respond<GymPrices>(prices);
  }

  @override
  Future<List<Plan>> plans(String gymId) {
    return _respond(_plans);
  }

  static const List<Coach> _coaches = <Coach>[
    Coach(
      id: 'c-ahmed',
      name: 'أحمد شعبان',
      specialty: CoachSpecialty.coach,
      headline: 'تنشيف وزيادة عضل',
      bio:
          'بدرّب من 2016، وبشتغل أكتر مع اللي عايز ينزل دهون من غير ما يخسر عضل. '
          'البرنامج بيتبني على 3 حصص في الأسبوع وتغذية بسيطة تقدر تعيش بيها.',
      area: 'الزمالك',
      years: 9,
      pricePerSession: 350,
      tags: <String>['تنشيف', 'حديد', 'مبتدئين'],
      certificates: <String>['شهادة مدرب معتمد ACE', 'دورة تأهيل إصابات'],
    ),
    Coach(
      id: 'c-mona',
      name: 'منى فتحي',
      specialty: CoachSpecialty.coach,
      headline: 'كروس فيت ولياقة',
      bio: 'حصص جماعية سريعة، بتركيز على القوة والتحمل. مناسبة لو وقتك ضيق '
          'وعايز نتيجة من غير ساعة ونص في الجيم.',
      area: 'مدينة نصر',
      years: 5,
      pricePerSession: 300,
      tags: <String>['كروس فيت', 'تحمل', 'حصص جماعية'],
      certificates: <String>['شهادة CrossFit Level 1'],
    ),
    Coach(
      id: 'n-sara',
      name: 'سارة منير',
      specialty: CoachSpecialty.nutritionist,
      headline: 'تغذية لخسارة الوزن',
      bio: 'بتعمل خطط أكل على الأكل المصري، من غير حرمان ومن غير مكمّلات. '
          'المتابعة أسبوعية بالوزن والقياسات.',
      area: 'المعادي',
      years: 7,
      pricePerSession: 250,
      monthlyPrice: 250,
      tags: <String>['خسارة وزن', 'أكل مصري', 'سكري'],
      certificates: <String>['بكالوريوس تغذية', 'ترخيص نقابة'],
    ),
    Coach(
      id: 'n-omar',
      name: 'عمر لطفي',
      specialty: CoachSpecialty.nutritionist,
      // Paid placement: he sits above سارة (4.9) although his own rating is
      // lower, and his card says «مميز» so nobody reads it as a rating.
      promoted: true,
      headline: 'تغذية رياضيين وتضخيم',
      bio: 'بيشتغل مع اللاعبين على زيادة وزن نظيفة وسعرات محسوبة، '
          'وبيبني الخطة حوالين تمرينك.',
      area: 'التجمع الخامس',
      years: 4,
      pricePerSession: 280,
      monthlyPrice: 300,
      tags: <String>['تضخيم', 'رياضيين', 'مكملات'],
      certificates: <String>['ماجستير تغذية رياضية'],
    ),
  ];

  @override
  final ProviderBillingStore _billing = ProviderBillingStore();
  final Map<String, ProviderBilling> _billingCache = <String, ProviderBilling>{};
  bool _billingLoaded = false;

  Future<void> _ensureBilling() async {
    if (_billingLoaded) {
      return;
    }
    _billingLoaded = true;
    _billingCache.addAll(await _billing.readAll());
  }

  /// The seeded accounts carry the codes the providers sent when they paid, so
  /// the owner opens the screen and finds something to activate rather than an
  /// empty list he has to fill in by hand.
  // Keyed by the provider account id in the demo record. A provider with no
  // code here shows the no-code line rather than an invented one.
  static const Map<String, String> _seedCodes = <String, String>{
    'p-iron': 'IP-8841-220',
    'p-ahmed': 'IP-3391-447',
    'p-sara': 'IP-6604-128',
    'p-vita': 'IP-1207-336',
  };

  @override
  Future<List<ProviderBilling>> providerBilling() async {
    await _requireOwner('اشتراكات المقدمين لصاحب المنصة بس.');
    await _ensureBilling();
    await _loadProviderState();
    final List<ProviderBilling> rows = <ProviderBilling>[];
    for (final ManagedProvider p in _managedProviders) {
      // A provider's account id and its gym id are not the same string: the
      // branches hang off the gym, so the dashboard id is the key.
      final String gymKey = p.dashboardId ?? p.id;
      final List<GymBranch> branches = p.kind == ProviderKind.gym
          ? (_branches[gymKey] ?? const <GymBranch>[])
          : const <GymBranch>[];
      if (branches.isEmpty) {
        rows.add(_billingCache[p.id] ??
            ProviderBilling(
              providerId: p.id,
              code: _seedCodes[p.id] ?? '',
              activeUntil: p.active
                  ? DateTime.now().add(Duration(days: p.daysLeft))
                  : null,
            ));
        continue;
      }
      // One record per branch: a branch that did not pay is its own problem.
      for (final GymBranch b in branches) {
        rows.add(_billingCache[b.id] ??
            ProviderBilling(
              providerId: p.id,
              branchId: b.id,
              code: _seedCodes[p.id] == null
                  ? ''
                  : '${_seedCodes[p.id]}-${b.id.toUpperCase()}',
              activeUntil: (_branchClosed[b.id] ?? false) || !p.active
                  ? null
                  : DateTime.now().add(Duration(days: p.daysLeft)),
            ));
      }
    }
    return _respond<List<ProviderBilling>>(rows);
  }

  @override
  Future<ProviderBilling> setProviderCode({
    required String providerId,
    required String code,
  }) async {
    await _requireOwner('كود الدفع لصاحب المنصة بس.');
    await _ensureBilling();
    final ProviderBilling next =
        (_billingCache[providerId] ?? ProviderBilling(providerId: providerId))
            .copyWith(code: code.trim());
    _billingCache[providerId] = next;
    await _billing.write(next);
    return _respond<ProviderBilling>(next);
  }

  @override
  Future<ProviderBilling> activateProvider({
    required String providerId,
    required int days,
    String? branchId,
  }) async {
    await _requireOwner('تفعيل مقدم لصاحب المنصة بس.');
    await _ensureBilling();
    final DateTime now = DateTime.now();
    final DateTime until = now.add(Duration(days: days));
    final String key = branchId ?? providerId;
    final ProviderBilling next =
        (_billingCache[key] ??
                ProviderBilling(providerId: providerId, branchId: branchId))
            .copyWith(activeUntil: until, branchId: branchId);
    _billingCache[key] = next;
    await _billing.write(next);
    // Paying for a branch opens it; the branch's own switch follows the money.
    if (branchId != null) {
      _branchClosed[branchId] = false;
      await _providerStore.saveBranchClosed(branchId, false);
    }
    // The provider's own account follows the platform's record, so activating
    // him is what opens his door rather than a second switch to remember.
    for (int i = 0; i < _managedProviders.length; i++) {
      final ManagedProvider p = _managedProviders[i];
      if (p.id != providerId) {
        continue;
      }
      _managedProviders[i] = ManagedProvider(
        id: p.id,
        name: p.name,
        kind: p.kind,
        subscription: p.subscription,
        daysLeft: days,
        active: true,
        email: p.email,
        phone: p.phone,
        since: p.since,
        grants: p.grants,
        dashboardId: p.dashboardId,
        freeUntil: p.freeUntil,
        freeOpenEnded: p.freeOpenEnded,
      );
    }
    return _respond<ProviderBilling>(next);
  }

  Future<List<PlatformHit>> searchPlatform(String term) async {
    await _requireOwner('بحث المنصة لصاحب المنصة بس.');
    final query = term.trim().toLowerCase();
    if (query.length < 2) return <PlatformHit>[];
    final digits = _digits(query);
    bool matches(Iterable<String> fields) =>
        fields.any((field) => field.toLowerCase().contains(query));
    final profiles = <String, Member>{
      for (final m in await _members.membersOnDevice()) m.id: m,
      _member.id: _member
    };
    final overview = await adminDashboard();
    return <PlatformHit>[
      for (final m in profiles.values)
        if (matches([m.name, m.memberCode]) ||
            (digits.length >= 4 && _digits(m.phone).contains(digits)))
          PlatformHit(PlatformHitKind.member, m.id, m.name, m.memberCode),
      for (final g in _gyms)
        if (matches([g.name, g.id, g.specialties]))
          PlatformHit(PlatformHitKind.gym, g.id, g.name, g.specialties,
              gymId: g.id),
      for (final b in _bookings)
        if (matches([b.code, b.id, b.memberName, b.gymName, b.planName]))
          PlatformHit(PlatformHitKind.booking, b.id, b.code,
              '${b.memberName} · ${b.gymName} · ${b.status.label} · ${dateRange(b.startDate, b.endsOn)}',
              gymId: b.gymId),
      for (final a in overview.applications)
        if (matches([a.name, a.id]))
          PlatformHit(PlatformHitKind.provider, a.id, a.name,
              '${a.kind.label} · طلب مستني الموافقة',
              applicationId: a.id),
      for (final pr in overview.providers)
        if (matches([pr.name, pr.id]))
          PlatformHit(PlatformHitKind.provider, pr.id, pr.name, pr.kind.label),
    ];
  }

  @override
  Future<GymDashboard> gymDashboard(String gymId) async {
    await _loadProviderState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final bookings = (await _gymBookings(gymId))
        .where((b) => b.gymId == gymId && b.status == BookingStatus.confirmed)
        .toList();
    final active = bookings
        .where((b) => !b.startDate.isAfter(now) && !b.endsOn.isBefore(today))
        .toList();
    final expiring = active
        .where((b) => !b.endsOn.isAfter(today.add(const Duration(days: 7))))
        .toList();
    final todayRows = bookings
        .where((b) =>
            _isToday(b.startDate) ||
            (_lastDoorVisit[b.id] != null &&
                _isToday(_lastDoorVisit[b.id]!.startedAt)))
        .toList();
    final visits = _receptionVisits
        .where((v) => v.gymId == gymId && _isToday(v.startedAt));
    return _respond<GymDashboard>(GymDashboard(
      gymId: gymId,
      gymName: (await gym(gymId))?.name ?? 'الجيم',
      checkInsToday: visits.length,
      activeMembers: active.map((b) => b.memberId).toSet().length,
      expiringSoon: expiring.map((b) => b.memberId).toSet().length,
      // The owner's switch, not a constant: a gym sees its offers open only
      // while the owner has granted it.
      // Only money that was really collected: a booking paid online, at this
      // gym, this month, still confirmed.
      onlineCollectedThisMonth: bookings
          .where((b) =>
              b.paymentMethod == PaymentMethod.onlineCard &&
              b.createdAt.year == now.year &&
              b.createdAt.month == now.month)
          .fold<int>(0, (int sum, b) => sum + b.amount),
      offersEnabled: _managedProviders
          .where((ManagedProvider p) => _gymIdForProvider(p) == gymId)
          .any((ManagedProvider p) => p.grantOn('offers')),
      grants: <String>{
        for (final ManagedProvider p in _managedProviders)
          if (_gymIdForProvider(p) == gymId) ...p.grants,
      },
      today: <DashboardBooking>[
        for (final b in todayRows)
          DashboardBooking(
              memberName: b.memberName,
              planName: b.planName,
              time: _lastDoorVisit[b.id] != null &&
                      _isToday(_lastDoorVisit[b.id]!.startedAt)
                  ? clockTime(_lastDoorVisit[b.id]!.startedAt)
                  : 'بيبدأ النهاردة',
              code: b.code,
              checkedIn: _lastDoorVisit[b.id] != null &&
                  _isToday(_lastDoorVisit[b.id]!.startedAt)),
      ],
      alerts: <DashboardAlert>[
        for (final b in expiring)
          DashboardAlert(
              title: b.memberName, detail: 'آخر يوم ${fullDate(b.endsOn)}'),
      ],
    ));
  }

  /// The gym's bookings, read where the member wrote them.
  ///
  /// A booking is written to `bookings/{id}` before the member is told it
  /// exists, so the desk's list has to read the same place: a list built from
  /// this device's memory shows the desk nothing that a member booked on his
  /// own phone. A demo gym has no documents on the server, and an empty answer
  /// for it is not evidence that it has no bookings — the sample rows are all
  /// that gym has.
  Future<List<Booking>> _gymBookings(String gymId) async {
    final BookingsSource? source = _bookingsSource;
    if (source != null) {
      try {
        final List<Booking> stored = await source.forGym(gymId);
        if (stored.isNotEmpty || !_gyms.any((Gym g) => g.id == gymId)) {
          return stored;
        }
      } catch (e) {
        debugPrint('Gym bookings read failed: $e');
      }
    }
    return _bookings.where((Booking b) => b.gymId == gymId).toList();
  }

  @override
  Future<ProviderDashboard> providerDashboard(String providerId) async {
    // Read from the provider list already in memory: the grants are loaded by
    // the admin screens that change them, and awaiting device storage here
    // would hold a provider's own dashboard behind a read it does not need.
    final String managed = _managedIdFor(providerId);
    final Set<String> grants = <String>{
      for (final ManagedProvider p in _managedProviders)
        if (p.id == managed || _gymIdForProvider(p) == providerId) ...p.grants,
    };
    // An invited account is its own provider. Falling back to another person's
    // dashboard would show a new gym the demo coach's money and clients.
    final ProviderDashboard? invited = _invitedDashboards[providerId];
    if (invited != null) {
      return _respond<ProviderDashboard>(_withGrants(invited, grants));
    }
    final ProviderDashboard? known = _providerDashboards[providerId];
    if (known != null) {
      return _respond<ProviderDashboard>(_withGrants(known, grants));
    }
    return _respond<ProviderDashboard>(
      _withGrants(
        _emptyDashboard(providerId, 'حساب مقدم', ProviderKind.coach),
        grants,
      ),
    );
  }

  /// The same dashboard with the owner's current switches attached: the seeded
  /// records are const, and the grants are read fresh on every call.
  ProviderDashboard _withGrants(ProviderDashboard d, Set<String> grants) =>
      ProviderDashboard(
        providerId: d.providerId,
        providerName: d.providerName,
        kind: d.kind,
        verified: d.verified,
        activeClients: d.activeClients,
        todayCount: d.todayCount,
        actionCount: d.actionCount,
        today: d.today,
        members: d.members,
        alerts: d.alerts,
        grants: grants,
      );

  /// Dashboards of accounts made by an invite, keyed by the invite's id.
  final Map<String, ProviderDashboard> _invitedDashboards =
      <String, ProviderDashboard>{};

  /// A provider the admin has just created: enabled, verified by the admin who
  /// made it, and with nobody in it yet.
  static ProviderDashboard _emptyDashboard(
    String id,
    String name,
    ProviderKind kind,
  ) =>
      ProviderDashboard(
        providerId: id,
        providerName: name,
        kind: kind,
        verified: true,
        activeClients: 0,
        todayCount: 0,
        actionCount: 0,
        today: <ProviderSession>[],
        members: <FollowUpMember>[],
        alerts: <DashboardAlert>[],
      );

  /// Two providers, one of each kind: the coach works from sessions, the
  /// nutritionist from a list of subscribed members.
  // Not const: a member's end date is counted from today, so the seed is built
  // when it is first read rather than frozen at compile time.
  static final Map<String, ProviderDashboard> _providerDashboards =
      <String, ProviderDashboard>{
    'c-ahmed': ProviderDashboard(
      providerId: 'c-ahmed',
      providerName: 'أحمد شعبان',
      kind: ProviderKind.coach,
      verified: true,
      activeClients: 18,
      todayCount: 4,
      actionCount: 3,
      today: <ProviderSession>[
        ProviderSession(
          memberName: 'طارق سليم',
          time: '6:00 م',
          kind: 'حصة فردية',
          place: 'الزمالك',
          done: true,
        ),
        ProviderSession(
          memberName: 'هبة عادل',
          time: '7:00 م',
          kind: 'حصة فردية',
          place: 'الزمالك',
        ),
        ProviderSession(
          memberName: 'كريم فؤاد',
          time: '8:00 م',
          kind: 'متابعة وزن',
          place: 'الزمالك',
        ),
        ProviderSession(
          memberName: 'ندى سمير',
          time: '9:15 م',
          kind: 'حصة فردية',
          place: 'مدينة نصر',
        ),
      ],
      members: <FollowUpMember>[],
      alerts: <DashboardAlert>[
        DashboardAlert(
          title: 'خطة كريم عدّت 4 أسابيع',
          detail: 'وقت تحديث التمرين والوزن.',
        ),
      ],
    ),
    'vita-sport': ProviderDashboard(
      providerId: 'vita-sport',
      providerName: 'فيتا سبورت',
      kind: ProviderKind.supplements,
      verified: true,
      activeClients: 24,
      todayCount: 0,
      actionCount: 0,
      today: <ProviderSession>[],
      members: <FollowUpMember>[],
      // No shipments and no stock: there is no store behind this type any
      // more, so nothing here can be waiting on a shipping number or a
      // reorder. An empty list is the honest answer, not a seeded order.
      alerts: <DashboardAlert>[],
    ),
    'iron-house': ProviderDashboard(
      providerId: 'iron-house',
      providerName: 'أيرون هاوس',
      kind: ProviderKind.gym,
      verified: true,
      activeClients: 4,
      todayCount: 12,
      actionCount: 2,
      today: <ProviderSession>[],
      members: <FollowUpMember>[
        FollowUpMember(
          id: 'm-1',
          name: 'كريم فؤاد',
          subscription: '3 شهور',
          since: 'من 20 أكتوبر',
          stage: FollowUpStage.planSent,
          endsAt: DateTime.now().add(const Duration(days: 42)),
          heightCm: 178,
          weightKg: 82.4,
          phone: '01012345678',
        ),
        FollowUpMember(
          id: 'm-2',
          name: 'هبة عادل',
          subscription: 'شهري',
          since: 'من 3 ديسمبر',
          stage: FollowUpStage.planSent,
          endsAt: DateTime.now().add(const Duration(days: 3)),
          heightCm: 165,
          weightKg: 61.2,
          phone: '01123456789',
        ),
        FollowUpMember(
          id: 'm-3',
          name: 'طارق سليم',
          subscription: 'شهري',
          since: 'من 12 نوفمبر',
          stage: FollowUpStage.planSent,
          endsAt: DateTime.now().add(const Duration(days: 6)),
          heightCm: 175,
          weightKg: 79.0,
          phone: '01234567890',
        ),
        FollowUpMember(
          id: 'm-4',
          name: 'يوسف حسن',
          subscription: 'يومي',
          since: 'من 28 نوفمبر',
          stage: FollowUpStage.planSent,
          endsAt: DateTime.now().add(const Duration(days: 20)),
          heightCm: 181,
          weightKg: 88.5,
          phone: '01098765432',
        ),
      ],
      alerts: <DashboardAlert>[],
    ),
    'n-sara': ProviderDashboard(
      providerId: 'n-sara',
      providerName: 'سارة منير',
      kind: ProviderKind.nutritionist,
      verified: true,
      activeClients: 6,
      todayCount: 2,
      actionCount: 2,
      today: <ProviderSession>[],
      members: <FollowUpMember>[
        FollowUpMember(
          id: 'm-1',
          name: 'كريم فؤاد',
          subscription: '3 شهور',
          since: 'من 20 أكتوبر',
          stage: FollowUpStage.measurementsDue,
          week: 'الأسبوع 7 من 12',
          endsAt: DateTime.now().add(const Duration(days: 42)),
          heightCm: 178,
          weightKg: 82.4,
          phone: '01012345678',
        ),
        FollowUpMember(
          id: 'm-2',
          name: 'هبة عادل',
          subscription: 'شهري',
          since: 'من 3 ديسمبر',
          stage: FollowUpStage.intakeOpen,
          week: 'الأسبوع 1 من 4',
          endsAt: DateTime.now().add(const Duration(days: 3)),
          heightCm: 165,
          weightKg: 61.2,
          phone: '01123456789',
        ),
        FollowUpMember(
          id: 'm-3',
          name: 'طارق سليم',
          subscription: 'شهري',
          since: 'من 12 نوفمبر',
          stage: FollowUpStage.planDue,
          week: 'الأسبوع 3 من 4',
          endsAt: DateTime.now().add(const Duration(days: 6)),
          heightCm: 175,
          weightKg: 79.0,
          phone: '01234567890',
        ),
        FollowUpMember(
          id: 'm-4',
          name: 'يوسف حسن',
          subscription: 'شهري',
          since: 'من 28 نوفمبر',
          stage: FollowUpStage.intakeClosed,
          week: 'الأسبوع 2 من 4',
          endsAt: DateTime.now().add(const Duration(days: 20)),
          heightCm: 181,
          weightKg: 88.5,
          phone: '01098765432',
        ),
        FollowUpMember(
          id: 'm-5',
          name: 'مي عبد الله',
          subscription: '3 شهور',
          since: 'من 15 نوفمبر',
          stage: FollowUpStage.planSent,
          week: 'الأسبوع 4 من 12',
          endsAt: DateTime.now().add(const Duration(days: 7)),
          heightCm: 162,
          weightKg: 58.9,
          phone: '01111222333',
        ),
        FollowUpMember(
          id: 'm-6',
          name: 'ندى سمير',
          subscription: 'شهري',
          since: 'من 1 ديسمبر',
          stage: FollowUpStage.planSent,
          week: 'الأسبوع 2 من 4',
          endsAt: DateTime.now().add(const Duration(days: 12)),
          heightCm: 170,
          weightKg: 66.3,
          phone: '01055667788',
        ),
      ],
      alerts: <DashboardAlert>[
        DashboardAlert(
          title: '2 قياسات الأسبوع ناقصة',
          detail: 'كريم ومحمد سامح لسه مسجلوش قياساتهم.',
          urgent: true,
        ),
        DashboardAlert(
          title: 'يوسف حسن مستني تفتحله الاستمارة',
          detail: 'مشترك من 11 يوم ولسه مبدأش.',
        ),
      ],
    ),
  };

  // ---- admin -------------------------------------------------------------
  // The three lists below are mutable because the admin's actions have to
  // stick for the rest of the session: approving an applicant has to remove
  // them from the queue and put them in the paying list.

  final List<ProviderApplication> _applications = <ProviderApplication>[
    const ProviderApplication(
      id: 'app-1',
      name: 'كابتن طارق منصور',
      kind: ProviderKind.coach,
      area: 'مدينة نصر',
      submitted: 'من 3 أيام',
      certificates: <String>[
        'شهادة تدريب معتمدة - 2021',
        'شهادة إسعافات أولية - 2025',
        'كارنيه نقابة',
      ],
    ),
    const ProviderApplication(
      id: 'app-2',
      name: 'سلمى سامي',
      kind: ProviderKind.nutritionist,
      area: 'المعادي',
      submitted: 'من 5 أيام',
      certificates: <String>[
        'بكالوريوس تغذية - 2020',
        'شهادة تسجيل مهني',
      ],
    ),
    const ProviderApplication(
      id: 'app-3',
      name: 'باور زون',
      kind: ProviderKind.gym,
      area: 'التجمع الخامس',
      submitted: 'من أسبوع',
      certificates: <String>[
        'رخصة تشغيل',
        'شهادة سلامة وصحة',
        'تأمين على المكان',
      ],
    ),
  ];

  final List<ManagedProvider> _managedProviders = <ManagedProvider>[
    ManagedProvider(
      id: 'p-iron',
      dashboardId: 'iron-house',
      name: 'أيرون هاوس',
      kind: ProviderKind.gym,
      subscription: '3 شهور',
      daysLeft: 42,
      active: true,
      email: 'iron.house@gymreach.test',
      phone: '01001234567',
      since: DateTime.now().subtract(const Duration(days: 120)),
      grants: const <String>{'offers', 'branches', 'community'},
    ),
    ManagedProvider(
      id: 'p-sara',
      dashboardId: 'n-sara',
      name: 'سارة منير',
      kind: ProviderKind.nutritionist,
      subscription: 'شهري',
      daysLeft: 8,
      active: true,
      email: 'sara.mounir@gymreach.test',
      phone: '01112223334',
      since: DateTime.now().subtract(const Duration(days: 52)),
      grants: const <String>{'plans', 'followup', 'community'},
    ),
    ManagedProvider(
      id: 'p-ahmed',
      dashboardId: 'c-ahmed',
      name: 'أحمد شعبان',
      kind: ProviderKind.coach,
      subscription: 'شهري',
      daysLeft: 3,
      active: true,
      email: 'ahmed.shaban@gymreach.test',
      phone: '01223334445',
      since: DateTime.now().subtract(const Duration(days: 27)),
      grants: const <String>{'sessions', 'availability', 'community'},
    ),
    ManagedProvider(
      id: 'p-vita',
      dashboardId: 'vita-sport',
      name: 'فيتا سبورت',
      kind: ProviderKind.supplements,
      subscription: 'شهري',
      daysLeft: 21,
      active: true,
      email: 'vita.sport@gymreach.test',
      phone: '01556667778',
      since: DateTime.now().subtract(const Duration(days: 9)),
      // Its page, its photo, its ads and its community. No catalogue and no
      // orders: there is no store behind this type.
      grants: const <String>{'photo', 'offers', 'prices', 'duration', 'community'},
    ),
    const ManagedProvider(
      id: 'p-elite',
      dashboardId: 'elite-gym',
      name: 'جيم النخبة',
      kind: ProviderKind.gym,
      subscription: '3 شهور',
      daysLeft: -2,
      active: false,
      email: 'elite@gymreach.test',
      phone: '01099887766',
    ),
  ];

  final List<PromotedEntry> _promoted = <PromotedEntry>[
    const PromotedEntry(
      id: 'p-iron',
      providerId: 'iron-house',
      name: 'أيرون هاوس',
      kind: ProviderKind.gym,
      promoted: true,
    ),
    const PromotedEntry(
      id: 'p-sara',
      providerId: 'n-sara',
      name: 'سارة منير',
      kind: ProviderKind.nutritionist,
      promoted: true,
    ),
    const PromotedEntry(
      id: 'p-ahmed',
      providerId: 'c-ahmed',
      name: 'أحمد شعبان',
      kind: ProviderKind.coach,
      promoted: false,
    ),
  ];

  /// The home carousel, built from who is promoted right now.
  ///
  /// It used to be a separate seeded list, so the owner's promotion switch
  /// moved nothing on the member's home: unpromoting a provider left his banner
  /// sitting there. Now the carousel is the promoted list, and each banner
  /// carries the provider's real id, so a tap opens that provider.
  List<PromoBanner> get _homeBanners => <PromoBanner>[
        for (final PromotedEntry e in _promoted)
          if (e.promoted)
            PromoBanner(
              id: 'promo-${e.id}',
              kicker: 'إعلان مدفوع · ${e.name}',
              title: switch (e.kind) {
                ProviderKind.gym => 'الاشتراك في ${e.name}',
                ProviderKind.coach => 'حصة تدريب مع ${e.name}',
                ProviderKind.nutritionist => 'خطة تغذية مع ${e.name}',
                ProviderKind.supplements => '${e.name}',
              },
              subtitle: switch (e.kind) {
                ProviderKind.gym => 'شوف الخطط والأسعار',
                ProviderKind.coach => 'مواعيد التدريب المتاحة',
                ProviderKind.nutritionist => 'متابعة أسبوعية',
                ProviderKind.supplements => 'شوف صفحة ${e.name}',
              },
              cta: switch (e.kind) {
                ProviderKind.gym => 'شوف الجيم',
                ProviderKind.coach => 'شوف المدرب',
                ProviderKind.nutritionist => 'شوف الأخصائي',
                ProviderKind.supplements => 'شوف الصفحة',
              },
              owner: switch (e.kind) {
                ProviderKind.gym => OfferOwner.gym,
                ProviderKind.coach => OfferOwner.coach,
                ProviderKind.nutritionist => OfferOwner.nutritionist,
                ProviderKind.supplements => OfferOwner.gym,
              },
              ownerId: e.providerId,
            ),
      ];

  AdminDashboard _adminSnapshot() => AdminDashboard(
        applications: List<ProviderApplication>.unmodifiable(_applications),
        providers: List<ManagedProvider>.unmodifiable(_managedProviders),
        promoted: List<PromotedEntry>.unmodifiable(_promoted),
      );

  /// Invites the admin has sent. A provider account exists from the moment it
  /// is invited: the address is the account.
  final List<ProviderInvite> _invites = <ProviderInvite>[];

  /// Which account sent each application, so approving it can open that
  /// account's own provider door and nothing else.
  final Map<String, String> _applicationEmails = <String, String>{};

  final ProviderStore _providerStore = ProviderStore();
  bool _providerLoaded = false;

  /// The queue and the invites are the two things a restart must not lose, so
  /// they are read back from the device once, before anything asks about them.
  Future<void> _loadProviderState() async {
    if (_providerLoaded) return;
    _providerLoaded = true;
    // A read that cannot reach device storage must not take a screen down with
    // it: the seeded state is still a valid answer.
    // A read that cannot reach device storage must not take a screen down with
    // it: the seeded state is still a valid answer, and the gym dashboard is
    // read by plain unit tests that never start a widget binding.
    try {
      await _loadProviderStateLocked();
    } on Object {
      return;
    }
  }

  Future<void> _loadProviderStateLocked() async {
    for (final ProviderApplication a in await _providerStore.applications()) {
      if (!_applications.any((ProviderApplication x) => x.id == a.id)) {
        _applications.add(a);
      }
    }
    _applicationEmails.addAll(await _providerStore.applicationEmails());
    final Map<String, Set<String>> savedGrants = await _providerStore.grants();
    if (savedGrants.isNotEmpty) {
      for (int i = 0; i < _managedProviders.length; i++) {
        final ManagedProvider p = _managedProviders[i];
        final Set<String>? saved = savedGrants[p.id];
        if (saved == null) continue;
        _managedProviders[i] = ManagedProvider(
          id: p.id,
          name: p.name,
          kind: p.kind,
          subscription: p.subscription,
          daysLeft: p.daysLeft,
          active: p.active,
          email: p.email,
          phone: p.phone,
          since: p.since,
          grants: saved,
        );
      }
    }
    _branchClosed.addAll(await _providerStore.closedBranches());
    for (final ProviderInvite i in await _providerStore.invites()) {
      if (!_invites.any((ProviderInvite x) => x.email == i.email)) {
        _invites.add(i);
      }
      _invitedDashboards[i.providerId] ??=
          _emptyDashboard(i.providerId, i.name, i.kind);
    }
  }

  @override
  Future<List<ProviderInvite>> providerInvites() async {
    await _loadProviderState();
    return _respond<List<ProviderInvite>>(List<ProviderInvite>.of(_invites));
  }

  @override
  Future<ProviderInvite> inviteProvider({
    required String name,
    required String email,
    required String phone,
    required ProviderKind kind,
    required String placement,
  }) async {
    await _requireOwner('دعوة مقدم لصاحب المنصة بس.');
    await _loadProviderState();
    final String digits = _providerDigits(phone);
    if (digits.isEmpty) {
      throw const GroupNotice('رقم الموبايل إجباري للمقدم.');
    }
    if (digits.length < 10 || digits.length > 13) {
      throw const GroupNotice('اكتب رقم موبايل صحيح للمقدم.');
    }
    final String key = canonicalEmail(email);
    final String id = 'inv-${key.hashCode.abs()}';
    final ProviderInvite invite = ProviderInvite(
      id: id,
      name: name.trim(),
      email: key,
      phone: digits,
      kind: kind,
      placement: placement.trim(),
      status: InviteStatus.pending,
      providerId: id,
    );
    _invites.removeWhere((ProviderInvite i) => i.email == key);
    _invites.insert(0, invite);
    // The account is new, so it gets the platform's free period too, and no
    // payment is asked of it while that period runs.
    final PlatformSettings settings = await platformSettings();
    if (settings.freePeriodSet) {
      final DateTime now = DateTime.now();
      _managedProviders.removeWhere((ManagedProvider p) => p.id == id);
      _managedProviders.add(ManagedProvider(
        id: id,
        name: invite.name,
        kind: kind,
        subscription: 'شهري',
        daysLeft: 0,
        active: true,
        email: key,
        phone: digits,
        since: now,
        freeUntil: settings.freePeriodEnd(now),
        freeOpenEnded: settings.freeOpenEnded,
      ));
    }
    // The account exists from the moment it is invited: this address signs in
    // to this dashboard, and it starts empty rather than borrowing the demo
    // coach's numbers.
    _invitedDashboards[id] = _emptyDashboard(id, invite.name, kind);
    await _providerStore.saveInvite(invite);
    return _respond<ProviderInvite>(invite);
  }

  /// Digits only, so "+20 100 123 4567" and "01001234567" are compared and
  /// stored the same way.
  static String _providerDigits(String phone) =>
      phone.replaceAll(RegExp(r'[^0-9]'), '');

  @override
  Future<bool> providerAccessOpen(String providerId) async {
    await _loadProviderState();
    for (final ManagedProvider p in _managedProviders) {
      if (p.id == providerId) {
        return _respond<bool>(p.active);
      }
    }
    // An invited provider whose record has not been listed yet is open: the
    // invite itself is the door, and only an explicit switch closes it.
    return _respond<bool>(_invites.any((ProviderInvite i) => i.providerId == providerId));
  }

  @override
  Future<ManagedProvider> addProviderByPhone(String phone) async {
    await _requireOwner('إضافة مقدم لصاحب المنصة بس.');
    await _loadProviderState();
    final String digits = _providerDigits(phone);
    if (digits.isEmpty) {
      throw const GroupNotice('اكتب رقم الموبايل اللي المقدم مسجل بيه.');
    }
    for (final ManagedProvider p in _managedProviders) {
      if (_providerDigits(p.phone) == digits) {
        return _respond<ManagedProvider>(p);
      }
    }
    throw const GroupNotice('مفيش مقدم مسجل بالرقم ده.');
  }

  @override
  Future<ProviderApplication> applyAsProvider({
    required ProviderKind kind,
    required String name,
    required String area,
    required String phone,
    required Map<String, String> answers,
    String note = '',
    double? lat,
    double? lng,
  }) async {
    await _loadProviderState();
    final String email = canonicalEmail(_activeEmail ?? '');
    if (email.isEmpty) {
      throw const GroupNotice('سجّل دخول الأول، وبعدها ابعت الطلب.');
    }
    if (name.trim().isEmpty || area.trim().isEmpty) {
      throw const GroupNotice('اكتب الاسم والمنطقة.');
    }
    final String digits = _providerDigits(phone);
    if (digits.isEmpty || digits.length < 10 || digits.length > 13) {
      throw const GroupNotice('اكتب رقم موبايل صحيح.');
    }
    for (final ApplicationField f in ApplicationFields.forKind(kind)) {
      if (f.required && (answers[f.key] ?? '').trim().isEmpty) {
        throw GroupNotice('اكتب ${f.label}.');
      }
    }
    final bool already = _applications
        .any((ProviderApplication a) => _applicationEmails[a.id] == email);
    if (already) {
      throw const GroupNotice('عندك طلب مستني المراجعة بالفعل.');
    }
    final ProviderApplication application = ProviderApplication(
      id: 'app-${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      kind: kind,
      area: area.trim(),
      phone: digits,
      submitted: 'النهاردة',
      certificates: <String>[
        for (final ApplicationField f in ApplicationFields.forKind(kind))
          if ((answers[f.key] ?? '').trim().isNotEmpty)
            '${f.label}: ${answers[f.key]!.trim()}',
        if (note.trim().isNotEmpty) note.trim(),
      ],
      lat: lat,
      lng: lng,
      answers: <String, String>{
        for (final ApplicationField f in ApplicationFields.forKind(kind))
          if ((answers[f.key] ?? '').trim().isNotEmpty)
            f.key: answers[f.key]!.trim(),
      },
    );
    _applications.add(application);
    _applicationEmails[application.id] = email;
    await _providerStore.addApplication(application, email);
    return _respond<ProviderApplication>(application);
  }

  @override
  Future<ProviderApplication> applyForGym({
    required String gymName,
    required String area,
    required String phone,
    required String note,
    double? lat,
    double? lng,
  }) async {
    await _loadProviderState();
    final String email = canonicalEmail(_activeEmail ?? '');
    if (email.isEmpty) {
      throw const GroupNotice('سجّل دخول الأول، وبعدها ابعت طلب الجيم.');
    }
    if (gymName.trim().isEmpty || area.trim().isEmpty) {
      throw const GroupNotice('اكتب اسم الجيم والمنطقة.');
    }
    final String digits = _providerDigits(phone);
    if (digits.isEmpty) {
      throw const GroupNotice('رقم الموبايل إجباري للجيم.');
    }
    if (digits.length < 10 || digits.length > 13) {
      throw const GroupNotice('اكتب رقم موبايل صحيح للجيم.');
    }
    final bool already = _applications
        .any((ProviderApplication a) => _applicationEmails[a.id] == email);
    if (already) {
      throw const GroupNotice('عندك طلب مستني المراجعة بالفعل.');
    }
    final ProviderApplication application = ProviderApplication(
      id: 'app-${DateTime.now().millisecondsSinceEpoch}',
      name: gymName.trim(),
      kind: ProviderKind.gym,
      area: area.trim(),
      phone: digits,
      submitted: 'النهاردة',
      certificates: <String>[
        if (note.trim().isNotEmpty) note.trim() else 'طلب من التطبيق',
      ],
      // The pin the gym typed and confirmed. Stored as given: if it is missing
      // the branch is unlocated, which is honest, rather than placed by guess.
      lat: lat,
      lng: lng,
    );
    _applications.add(application);
    _applicationEmails[application.id] = email;
    await _providerStore.addApplication(application, email);
    return _respond<ProviderApplication>(application);
  }

  @override
  Future<ProviderInvite?> providerFor(String email) async {
    await _loadProviderState();
    final String key = canonicalEmail(email);
    for (final ProviderInvite i in _invites) {
      if (i.email == key) {
        return _respond<ProviderInvite?>(i);
      }
    }
    // A provider the owner added from its number has a record but no invite.
    // Its registered address is still the account, so it opens the same
    // dashboard through the same gate.
    for (final ManagedProvider p in _managedProviders) {
      if (canonicalEmail(p.email) == key) {
        return _respond<ProviderInvite?>(ProviderInvite(
          id: 'inv-${p.id}',
          name: p.name,
          email: key,
          phone: p.phone,
          kind: p.kind,
          placement: '',
          status: InviteStatus.accepted,
          providerId: p.id,
        ));
      }
    }
    return _respond<ProviderInvite?>(null);
  }

  @override
  Future<AdminDashboard> adminDashboard() async {
    await _requireOwner('لوحة المنصة لصاحب المنصة بس.');
    await _loadProviderState();
    return _respond<AdminDashboard>(_adminSnapshot());
  }

  @override
  Future<AdminDashboard> reviewApplication({
    required String applicationId,
    required bool approve,
  }) async {
    await _requireOwner('مراجعة الطلبات لصاحب المنصة بس.');
    await _loadProviderState();
    final int i = _applications
        .indexWhere((ProviderApplication a) => a.id == applicationId);
    if (i >= 0) {
      final ProviderApplication a = _applications.removeAt(i);
      final String? applicant = _applicationEmails.remove(a.id);
      await _providerStore.removeApplication(a.id);
      if (approve) {
        // A new account starts in the platform's free period, if the owner has
        // set one: the same days for a gym, a coach and a member.
        final PlatformSettings settings = await platformSettings();
        final DateTime now = DateTime.now();
        _managedProviders.add(
          ManagedProvider(
            id: 'p-${a.id}',
            name: a.name,
            kind: a.kind,
            subscription: 'شهري',
            daysLeft: settings.freePeriodSet ? 0 : 30,
            active: true,
            since: now,
            freeUntil: settings.freePeriodEnd(now),
            freeOpenEnded: settings.freeOpenEnded,
          ),
        );
        // Approval is what opens the door. The applicant's own address becomes
        // the account, so the member who applied is the one who lands on the
        // dashboard, and nobody else.
        if (applicant != null && applicant.isNotEmpty) {
          await inviteProvider(
            name: a.name,
            email: applicant,
            phone: a.phone,
            kind: a.kind,
            placement: a.area,
          );
        }
      }
    }
    return _respond<AdminDashboard>(_adminSnapshot());
  }

  @override
  Future<AdminDashboard> setProviderSuspended({
    required String providerId,
    required bool suspended,
  }) async {
    await _requireOwner('إيقاف مقدم لصاحب المنصة بس.');
    await _loadProviderState();
    for (int i = 0; i < _managedProviders.length; i++) {
      final ManagedProvider p = _managedProviders[i];
      if (p.id == providerId) {
        // Every other field is carried over: suspending a provider must not
        // quietly wipe its registered address, its number or its grants.
        _managedProviders[i] = ManagedProvider(
          id: p.id,
          name: p.name,
          kind: p.kind,
          subscription: p.subscription,
          daysLeft: p.daysLeft,
          active: !suspended,
          email: p.email,
          phone: p.phone,
          since: p.since,
          grants: p.grants,
        );
      }
    }
    return _respond<AdminDashboard>(_adminSnapshot());
  }

  /// Which branches the owner has closed. Closing is a state, not a deletion:
  /// the branch keeps its history and its members keep theirs.
  final Map<String, bool> _branchClosed = <String, bool>{};

  @override
  Future<ProviderDetail> providerDetail(String providerId) async {
    await _loadProviderState();
    final ManagedProvider provider = _managedProviders.firstWhere(
      (ManagedProvider p) => p.id == providerId,
      orElse: () => _managedProviders.first,
    );
    final List<BranchStatus> branches = <BranchStatus>[];
    if (provider.kind == ProviderKind.gym) {
      final String gymId = _gymIdForProvider(provider);
      final GymProfile profile = await gymProfile(gymId, includeClosed: true);
      final DateTime now = DateTime.now();
      for (final GymBranch b in profile.branches) {
        final List<Booking> live = _bookings
            .where((Booking bk) =>
                bk.gymId == gymId &&
                bk.branchId == b.id &&
                bk.status == BookingStatus.confirmed &&
                !bk.endsOn.isBefore(DateTime(now.year, now.month, now.day)))
            .toList();
        branches.add(BranchStatus(
          id: b.id,
          name: b.name,
          area: b.area,
          open: !(_branchClosed[b.id] ?? false),
          activeBookings: live.length,
          activeMemberships:
              live.map((Booking bk) => bk.memberId).toSet().length,
        ));
      }
    }
    return _respond<ProviderDetail>(
        ProviderDetail(provider: provider, branches: branches));
  }

  /// The gym a managed provider row stands for. The seeded row ids and the gym
  /// ids are not the same string, so this is mapped once rather than guessed.
  String _gymIdForProvider(ManagedProvider provider) {
    switch (provider.id) {
      case 'p-iron':
        return 'iron-house';
      case 'p-elite':
        return 'elite-gym';
      default:
        return provider.id;
    }
  }

  @override
  Future<AdminDashboard> setProviderGrant({
    required String providerId,
    required String grant,
    required bool enabled,
  }) async {
    await _loadProviderState();
    for (int i = 0; i < _managedProviders.length; i++) {
      final ManagedProvider p = _managedProviders[i];
      if (p.id != providerId) continue;
      final Set<String> next = Set<String>.of(p.grants);
      if (enabled) {
        next.add(grant);
      } else {
        next.remove(grant);
      }
      _managedProviders[i] = ManagedProvider(
        id: p.id,
        name: p.name,
        kind: p.kind,
        subscription: p.subscription,
        daysLeft: p.daysLeft,
        active: p.active,
        email: p.email,
        phone: p.phone,
        since: p.since,
        grants: next,
      );
      await _providerStore.saveGrants(p.id, next);
    }
    return _respond<AdminDashboard>(_adminSnapshot());
  }

  @override
  Future<AdminDashboard> setBranchOpen({
    required String gymId,
    required String branchId,
    required bool open,
  }) async {
    await _loadProviderState();
    // The gym that owns the branch and the platform owner both open and close
    // it; a member never does.
    await _mayEditBranch(branchId);
    _branchClosed[branchId] = !open;
    await _providerStore.saveBranchClosed(branchId, !open);
    return _respond<AdminDashboard>(_adminSnapshot());
  }

  @override
  Future<AdminDashboard> setPromoted({
    required String entryId,
    required bool promoted,
  }) async {
    for (int i = 0; i < _promoted.length; i++) {
      final PromotedEntry e = _promoted[i];
      if (e.id == entryId) {
        _promoted[i] = PromotedEntry(
          id: e.id,
          providerId: e.providerId,
          name: e.name,
          kind: e.kind,
          promoted: promoted,
        );
      }
    }
    return _respond<AdminDashboard>(_adminSnapshot());
  }

  // ---- nutrition follow-up ----------------------------------------------
  // One subscription, one intake. The checks below are the same ones a server
  // would run; the screens are not trusted to enforce them.

  NutritionSubscription? _nutritionSub;
  IntakeForm? _intake;

  // -------------------------------------------------------------------
  // Entitlements
  // -------------------------------------------------------------------

  /// A fresh member starts with no grants: browsing and booking are free, the
  /// follow-up layer is not open yet.
  Set<Grant> get _grants =>
      _grantsByAccount.putIfAbsent(_activeEmail ?? '', () => <Grant>{});

  @override
  Future<Entitlements> entitlements() async {
    final email = _activeEmail;
    final Member? me = _member;
    // A new account is a full account for the platform's free period: no
    // premium label, no payment prompt, and no grant to buy.
    bool freePeriod = false;
    if (me != null) {
      final PlatformSettings settings = await platformSettings();
      freePeriod = settings.coversAt(me.joinedAt, DateTime.now());
    }
    return _respond<Entitlements>(Entitlements(<Grant>{
      ..._grants,
      if (freePeriod) Grant.premium,
      if (demoOpenPremium) Grant.premium,
      // Owner is the record. No address carries a grant, including the demo
      // account's: its address is printed in the app.
      if (await _isOwner(email)) Grant.premium
    }));
  }

  /// Demo and previews only: the real implementation gets grants from the
  /// server, which is the only thing that can know whether the member paid.
  @override
  Future<void> activateGrant(Grant grant) async {
    _grants.add(grant);
  }

  @override
  Future<void> revokeGrant(Grant grant) async {
    _grants.remove(grant);
  }

  void grant(Grant grant) => _grants.add(grant);

  void revoke(Grant grant) => _grants.remove(grant);

  // -------------------------------------------------------------------
  // Chat
  // -------------------------------------------------------------------

  /// Threads the member can open. The list is the permission check: a provider
  /// the member is not subscribed to has no thread, so nothing else has to
  /// remember to hide it.
  static final Map<String, List<ChatMessage>> _chats =
      <String, List<ChatMessage>>{};
  static bool _chatsSeeded = false;

  void _seedChats() {
    if (_chatsSeeded) {
      return;
    }
    _chatsSeeded = true;
    final DateTime now = DateTime.now();
    _chats['ch-ahmed'] = <ChatMessage>[
      ChatMessage(
        id: 'm1',
        threadId: 'ch-ahmed',
        from: ChatParty.provider,
        body: 'أهلاً بيك. جاهز نبدأ الأسبوع ده؟',
        sentAt: now.subtract(const Duration(days: 2, hours: 3)),
        readAt: now.subtract(const Duration(days: 2, hours: 2)),
      ),
      ChatMessage(
        id: 'm2',
        threadId: 'ch-ahmed',
        from: ChatParty.member,
        body: 'جاهز. بس عايز أعرف أبدأ بأوزان خفيفة ولا أثقل على طول؟',
        sentAt: now.subtract(const Duration(days: 2, hours: 1)),
        readAt: now.subtract(const Duration(days: 1, hours: 20)),
      ),
      ChatMessage(
        id: 'm3',
        threadId: 'ch-ahmed',
        from: ChatParty.provider,
        body: 'ابدأ خفيف أول أسبوعين، وبعدها نزوّد. هبعتلك التمرين قبل الحصة.',
        sentAt: now.subtract(const Duration(hours: 5)),
      ),
    ];
    if (_nutritionSub != null) {
      _chats['ch-sara'] = <ChatMessage>[
        ChatMessage(
          id: 's1',
          threadId: 'ch-sara',
          from: ChatParty.provider,
          body: 'استلمت الاستمارة. هجهز الخطة وترجعلك قبل آخر الأسبوع.',
          sentAt: now.subtract(const Duration(days: 1, hours: 4)),
        ),
      ];
    }
  }

  /// The providers the member is subscribed to, which is exactly who they can
  /// message.
  /// A thread with a gym is open while the member's subscription to that gym
  /// is running, and it closes when the membership ends. The gym is the id in
  /// the thread's name, so the gate needs nothing but the subscription list.
  Future<bool> _gymThreadOpen(String threadId) async {
    if (!threadId.startsWith('ch-gym-')) {
      return false;
    }
    final String gymId = threadId.substring('ch-gym-'.length);
    final List<MemberSubscription> subs =
        await _subscriptions.read(_member.id);
    final DateTime now = DateTime.now();
    return subs.any((MemberSubscription s) =>
        s.gymId == gymId &&
        s.canceledAt == null &&
        s.endsAt.isAfter(now));
  }

  bool _chatOpenSync(String threadId) {
    _seedChats();
    if (threadId == 'ch-sara') {
      return _nutritionSub != null;
    }
    if (threadId.startsWith('ch-gym-')) {
      // Answered by the async check; a sync caller never gets a gym thread
      // without going through _chatOpen first.
      return _chats.containsKey(threadId);
    }
    return _chats.containsKey(threadId);
  }

  Future<bool> _chatOpenAsync(String threadId) async {
    if (threadId.startsWith('ch-gym-')) {
      return _gymThreadOpen(threadId);
    }
    return _chatOpenSync(threadId);
  }

  @override
  Future<List<ChatThread>> chatThreads() async {
    _seedChats();
    final List<ChatThread> threads = <ChatThread>[];
    void add(String id, String providerId, String name, String role) {
      final List<ChatMessage>? msgs = _chats[id];
      if (msgs == null || msgs.isEmpty) {
        return;
      }
      final ChatMessage last = msgs.last;
      threads.add(ChatThread(
        id: id,
        providerId: providerId,
        providerName: name,
        providerRole: role,
        lastMessage: last.body,
        lastAt: last.sentAt,
        unreadForMember:
            msgs.where((ChatMessage m) => !m.isMine && !m.isRead).length,
      ));
    }

    add('ch-ahmed', 'c-ahmed', 'أحمد شعبان', 'مدرب');
    if (_nutritionSub != null) {
      add('ch-sara', 'n-sara', 'سارة منير', 'أخصائي تغذية');
    }
    // One thread per gym he is subscribed to right now. It appears the moment
    // he subscribes and goes when the membership ends, because the list is
    // built from the subscriptions themselves.
    final DateTime now = DateTime.now();
    final List<MemberSubscription> subs =
        await _subscriptions.read(_member.id);
    for (final MemberSubscription sub in subs) {
      if (sub.canceledAt != null || !sub.endsAt.isAfter(now)) {
        continue;
      }
      final String id = 'ch-gym-${sub.gymId}';
      final List<ChatMessage>? msgs = _chats[id];
      if (msgs == null || msgs.isEmpty) {
        // A thread with nothing in it yet still exists: the gym can write
        // first, and the member sees where to answer.
        threads.add(ChatThread(
          id: id,
          providerId: sub.gymId,
          providerName: sub.gymName,
          providerRole: 'جيم',
          lastMessage: 'ابتدوا الكلام مع الجيم',
          lastAt: sub.startedAt,
          unreadForMember: 0,
        ));
        continue;
      }
      add(id, sub.gymId, sub.gymName, 'جيم');
    }
    threads.sort((ChatThread a, ChatThread b) => b.lastAt.compareTo(a.lastAt));
    return _respond<List<ChatThread>>(threads);
  }

  @override
  Future<List<ChatMessage>> chatMessages(String threadId) async {
    if (!await _chatOpenAsync(threadId)) {
      throw StateError('مفيش اشتراك مع الجهة دي، فمفيش رسايل.');
    }
    return _respond<List<ChatMessage>>(
      List<ChatMessage>.unmodifiable(_chats[threadId] ?? const <ChatMessage>[]),
    );
  }

  @override
  Future<ChatMessage> sendChatMessage({
    required String threadId,
    required String body,
  }) async {
    // The same refusal the server would give: a member cannot write into a
    // thread they are not subscribed to, and an empty message is not a message.
    if (!await _chatOpenAsync(threadId)) {
      throw StateError('مفيش اشتراك مع الجهة دي، فمفيش رسايل.');
    }
    final String text = body.trim();
    if (text.isEmpty) {
      throw StateError('الرسالة فاضية.');
    }
    final ChatMessage message = ChatMessage(
      id: 'm-${DateTime.now().microsecondsSinceEpoch}',
      threadId: threadId,
      from: ChatParty.member,
      body: text,
      sentAt: DateTime.now(),
    );
    _chats.putIfAbsent(threadId, () => <ChatMessage>[]).add(message);
    return _respond<ChatMessage>(message);
  }

  @override
  Future<void> markChatRead(String threadId) async {
    final List<ChatMessage>? msgs = _chats[threadId];
    if (msgs == null) {
      return;
    }
    final DateTime at = DateTime.now();
    for (int i = 0; i < msgs.length; i++) {
      if (!msgs[i].isMine && !msgs[i].isRead) {
        msgs[i] = msgs[i].markedRead(at);
      }
    }
  }

  // -------------------------------------------------------------------
  // The gym's side of the same threads
  // -------------------------------------------------------------------

  @override
  Future<List<ChatThread>> gymChatThreads(String gymId) async {
    _seedChats();
    // The demo has one member identity, so the gym's inbox holds the member
    // whose subscription it is reading: a real backend lists every member with
    // a running subscription, and the gate is the same one.
    final List<MemberSubscription> subs =
        await _subscriptions.read(_member.id);
    final DateTime now = DateTime.now();
    final MemberSubscription? mine = subs
        .where((MemberSubscription s) =>
            s.gymId == gymId && s.canceledAt == null && s.endsAt.isAfter(now))
        .toList()
        .firstOrNull;
    if (mine == null) {
      return _respond<List<ChatThread>>(const <ChatThread>[]);
    }
    final String id = 'ch-gym-$gymId';
    final List<ChatMessage> msgs = _chats[id] ?? <ChatMessage>[];
    return _respond<List<ChatThread>>(<ChatThread>[
      ChatThread(
        id: id,
        providerId: _member.id,
        providerName: _member.name,
        providerRole: 'عضو',
        lastMessage: msgs.isEmpty ? 'لسه مفيش رسايل' : msgs.last.body,
        lastAt: msgs.isEmpty ? mine.startedAt : msgs.last.sentAt,
        unreadForMember:
            msgs.where((ChatMessage m) => m.isMine && !m.isRead).length,
      ),
    ]);
  }

  @override
  Future<List<ChatMessage>> gymChatMessages(String threadId) async {
    if (!await _chatOpenAsync(threadId)) {
      throw StateError('العضوية خلصت، فمفيش رسايل.');
    }
    return _respond<List<ChatMessage>>(
      List<ChatMessage>.unmodifiable(_chats[threadId] ?? const <ChatMessage>[]),
    );
  }

  @override
  Future<ChatMessage> sendGymChatMessage({
    required String threadId,
    required String body,
  }) async {
    if (!await _chatOpenAsync(threadId)) {
      throw StateError('العضوية خلصت، فمفيش رسايل.');
    }
    final String text = body.trim();
    if (text.isEmpty) {
      throw StateError('الرسالة فاضية.');
    }
    final ChatMessage message = ChatMessage(
      id: 'm-${DateTime.now().microsecondsSinceEpoch}',
      threadId: threadId,
      from: ChatParty.provider,
      body: text,
      sentAt: DateTime.now(),
    );
    _chats.putIfAbsent(threadId, () => <ChatMessage>[]).add(message);
    return _respond<ChatMessage>(message);
  }

  @override
  Future<ChatMessage> sendGymOfferInChat({
    required String threadId,
    required String offerId,
  }) async {
    if (!await _chatOpenAsync(threadId)) {
      throw StateError('العضوية خلصت، فمفيش رسايل.');
    }
    final String gymId = threadId.substring('ch-gym-'.length);
    final List<GymOffer> offers = await providerOffers(gymId);
    GymOffer? chosen;
    for (final GymOffer o in offers) {
      if (o.id == offerId) {
        chosen = o;
      }
    }
    if (chosen == null) {
      throw StateError('العرض ده مش موجود في الجيم ده.');
    }
    final String body = chosen.priceAfter > 0
        ? 'عرض: ${chosen.title} — ${egp(chosen.priceAfter)}'
        : 'عرض: ${chosen.title}';
    final ChatMessage message = ChatMessage(
      id: 'm-${DateTime.now().microsecondsSinceEpoch}',
      threadId: threadId,
      from: ChatParty.provider,
      body: body,
      sentAt: DateTime.now(),
      offerId: chosen.id,
    );
    _chats.putIfAbsent(threadId, () => <ChatMessage>[]).add(message);
    return _respond<ChatMessage>(message);
  }

  @override
  Future<NutritionSubscription?> nutritionSubscription(
      String providerId) async {
    return _respond<NutritionSubscription?>(_nutritionSub);
  }

  @override
  Future<NutritionSubscription> subscribeToNutrition(String providerId) async {
    _nutritionSub ??= const NutritionSubscription(
      providerId: 'n-sara',
      providerName: 'سارة منير',
      plan: 'شهري',
      startedOn: 'من النهاردة',
      active: true,
    );
    return _respond<NutritionSubscription>(_nutritionSub!);
  }

  @override
  Future<IntakeForm?> intake({
    required String memberId,
    required Actor as,
  }) async {
    if (_nutritionSub == null) {
      return _respond<IntakeForm?>(null);
    }
    final IntakeForm? form = _intake;
    if (form == null) {
      return _respond<IntakeForm?>(null);
    }
    // The provider reads the member's answers; it does not write them.
    if (as == Actor.provider && !form.submitted) {
      return _respond<IntakeForm?>(form);
    }
    return _respond<IntakeForm?>(form);
  }

  @override
  Future<IntakeForm> openIntake(String memberId) async {
    if (_nutritionSub == null) {
      throw const PermissionDenied('مفيش اشتراك، مفيش استمارة.');
    }
    _intake ??= IntakeForm(
      memberId: memberId,
      memberName: 'طارق سليم',
      sex: 'ذكر',
      heightCm: 178,
      weightKg: 84,
      ageYears: 28,
      opened: true,
      submitted: false,
    );
    _intake = _intake!.copyWith(opened: true);
    return _respond<IntakeForm>(_intake!);
  }

  @override
  Future<IntakeForm> submitIntake(IntakeForm form, {required Actor as}) async {
    if (as != Actor.member) {
      throw const PermissionDenied('الاستمارة بيملاها العضو نفسه.');
    }
    if (_nutritionSub == null) {
      throw const PermissionDenied('مفيش اشتراك، مفيش استمارة.');
    }
    if (!(_intake?.opened ?? false)) {
      throw const PermissionDenied('الاستمارة لسه مقفولة من الأخصائي.');
    }
    _intake = form.copyWith(submitted: true, opened: true);
    return _respond<IntakeForm>(_intake!);
  }

  // ---- coach sessions ----------------------------------------------------

  static const Map<String, List<CoachSessionOffer>> _sessionOffers =
      <String, List<CoachSessionOffer>>{
    'c-ahmed': <CoachSessionOffer>[
      CoachSessionOffer(
        id: 's-single',
        kind: SessionKind.single,
        title: 'حصة فردية',
        sessions: 1,
        price: 350,
      ),
      CoachSessionOffer(
        id: 's-pack4',
        kind: SessionKind.pack,
        title: 'باقة 4 حصص',
        sessions: 4,
        price: 1200,
        durationDays: 30,
      ),
    ],
    'c-mona': <CoachSessionOffer>[
      CoachSessionOffer(
        id: 's-single',
        kind: SessionKind.single,
        title: 'حصة فردية',
        sessions: 1,
        price: 300,
      ),
      CoachSessionOffer(
        id: 's-pack4',
        kind: SessionKind.pack,
        title: 'باقة 4 حصص',
        sessions: 4,
        price: 1000,
        durationDays: 31,
      ),
    ],
  };

  int _sessionSequence = 1000;

  @override
  Future<List<CoachSessionOffer>> coachSessionOffers(String coachId) async {
    return _respond<List<CoachSessionOffer>>(
      _sessionOffers[coachId] ?? _sessionOffers['c-ahmed']!,
    );
  }

  /// The member-facing list: the seeded coaches plus every trainer or
  /// nutritionist the owner has approved and not suspended.
  ///
  /// This used to read a hardcoded const list alone, so approving an applicant
  /// wrote a ManagedProvider and an invite that no member screen could see. The
  /// record approval writes is now a record this reads.
  List<Coach> get _memberFacingCoaches {
    final List<Coach> all = List<Coach>.of(_coaches);
    for (final ManagedProvider p in _managedProviders) {
      if (!p.active) {
        continue;
      }
      final CoachSpecialty? specialty = p.kind == ProviderKind.coach
          ? CoachSpecialty.coach
          : (p.kind == ProviderKind.nutritionist
              ? CoachSpecialty.nutritionist
              : null);
      if (specialty == null) {
        continue;
      }
      // A provider the seed already carries is not listed twice.
      if (all.any((Coach c) => c.name == p.name || c.id == p.dashboardId)) {
        continue;
      }
      all.add(_coachFromProvider(p, specialty));
    }
    return all;
  }


  /// What the app knows about a provider the owner approved: the name, the kind
  /// and the address they registered with. Nothing is invented to fill the
  /// gaps, so the card says it has no rating and no price yet rather than
  /// showing a figure nobody gave.
  Coach _coachFromProvider(ManagedProvider p, CoachSpecialty specialty) => Coach(
        id: p.dashboardId ?? p.id,
        name: p.name,
        specialty: specialty,
        headline: specialty == CoachSpecialty.coach
            ? 'مدرب جديد على فورما رادار'
            : 'أخصائي تغذية جديد على فورما رادار',
        bio: '',
        area: '',
        rating: 0,
        reviews: 0,
        years: 0,
        pricePerSession: 0,
        tags: const <String>[],
        certificates: const <String>[],
      );

  @override
  Future<List<Coach>> coaches({CoachSpecialty? specialty}) async {
    await _loadProviderState();
    final List<Coach> source = _memberFacingCoaches;
    final List<Coach> list = specialty == null
        ? source
        : source.where((Coach c) => c.specialty == specialty).toList();
    return _respond<List<Coach>>(await _withRatings(list));
  }

  // ---- Coaches: their photo and their ratings ---------------------------
  //
  // Nothing here is seeded. A coach starts with no photo and no rating, and
  // the card says exactly that, because a star figure nobody gave is a lie the
  // member cannot check.

  @override
  Future<Uint8List?> coachPhoto(String coachId) async {
    try {
      return await _coachMedia.photo(coachId);
    } catch (_) {
      // No store available (a test, or a device without the plugin): a coach
      // simply has no photo, and the card shows his initial.
      return null;
    }
  }

  @override
  Future<void> setCoachPhoto(String coachId, Uint8List bytes) =>
      _coachMedia.writePhoto(coachId, bytes);

  @override
  Future<List<int>> coachRatings(String coachId) async {
    try {
      return await _coachMedia.ratings(coachId);
    } catch (_) {
      return <int>[];
    }
  }

  @override
  Future<void> rateCoach(String coachId, int stars, {String note = ''}) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError('التقييم من نجمة لخمس');
    }
    // A member reviews a provider he has actually used. Somebody who has never
    // trained with this coach does not get to leave stars on him.
    if (!await canRateProvider(coachId)) {
      throw StateError('التقييم للي اتدرب مع المدرب.');
    }
    final DateTime now = DateTime.now();
    // One rating and one review per member per provider: rating again replaces
    // his own, so three taps are one opinion rather than three.
    await _coachMedia.setRating(coachId, _member.id, stars);
    final List<CoachReview> existing = await _coachMedia.reviews(coachId);
    final CoachReview? mine = existing
        .where((CoachReview r) => r.memberId == _member.id)
        .firstOrNull;
    await _coachMedia.setReview(CoachReview(
      id: mine?.id ?? 'r-${now.microsecondsSinceEpoch}',
      providerId: coachId,
      memberName: _member.name,
      memberId: _member.id,
      stars: stars,
      at: now,
      note: note.trim(),
    ));
  }

  @override
  Future<bool> canRateProvider(String providerId) async {
    // A coach: he is in that coach's community. A gym: a visit there, or a
    // membership he holds. Nothing else counts, and nothing reads a finished
    // session any more.
    // The list itself is premium-gated, and a member who cannot open it is
    // simply not in any community yet: that is a no, not an error.
    bool inCoachCommunity = false;
    try {
      final List<CommunityGroup> groups =
          await _asCommunity((GroupAuthority who) => _community.list(who));
      inCoachCommunity = groups.any((CommunityGroup g) =>
          g.scope == CommunityScope.coach &&
          g.scopeId == providerId &&
          g.join == GroupDecision.approved);
    } on GroupNotice {
      inCoachCommunity = false;
    }
    if (inCoachCommunity) {
      return true;
    }
    if (_visits.any((Visit v) => v.gymId == providerId)) {
      return true;
    }
    final List<MemberSubscription> subs =
        await memberSubscriptions(_member.id);
    return subs.any((MemberSubscription s) => s.gymId == providerId);
  }


  @override
  @override
  Future<List<InBodyReading>> inBodyReadings(String memberId) async {
    try {
      return await _inBody.read(memberId);
    } catch (_) {
      return <InBodyReading>[];
    }
  }

  @override
  Future<void> saveInBodyReading(InBodyReading reading) async {
    await _inBody.add(reading);
  }

  @override
  Future<InBodyShareChoice> inBodyShare(String memberId) async =>
      _inBodyShare.read(memberId);

  @override
  @override
  Future<List<GymEntry>> gymEntries(String gymId) async {
    final List<GymEntry> rows = await _gymEntries.read(gymId);
    rows.sort((GymEntry a, GymEntry b) => b.at.compareTo(a.at));
    return rows;
  }

  @override
  Future<GymDashTabSettings> gymTabs(String gymId) async => _gymTabs.read(gymId);

  @override
  Future<void> setGymTabs(String gymId, GymDashTabSettings settings) async =>
      _gymTabs.write(gymId, settings);

  @override
  Future<MemberGoal> memberGoal(String memberId) async =>
      _memberGoal.read(memberId);

  @override
  Future<void> memberGoalSave(String memberId, MemberGoal goal) async =>
      _memberGoal.write(memberId, goal);

  @override
  Future<void> inBodyShareSave(
    String memberId,
    InBodyShareChoice choice,
  ) async =>
      _inBodyShare.write(memberId, choice);

  /// A coach's cover. In the demo there is no upload, so the bundled demo
  /// photograph stands in for it; the moment a real cover is written it wins.
  Future<Uint8List?> providerCover(String providerId) async {
    final Uint8List? uploaded = await _coachMedia.cover(providerId);
    if (uploaded != null) {
      return uploaded;
    }
    // Demo only: assets/demo/ is the seed's own folder and is never where an
    // upload is written.
    final ByteData asset = await rootBundle.load(demoCoverAsset);
    return asset.buffer.asUint8List();
  }

  @override
  Future<void> setProviderCover(String providerId, Uint8List bytes) =>
      _coachMedia.writeCover(providerId, bytes);

  final GymGalleryStore _galleryStore = GymGalleryStore();

  /// The last gallery read or written on this run of the app, so a page that
  /// rebuilds does not decode every photo again.
  final Map<String, GymGallery> _galleryCache = <String, GymGallery>{};

  @override
  Future<GymGallery> gymGallery(String gymId) async {
    final GymGallery? cached = _galleryCache[gymId];
    if (cached != null) {
      return cached;
    }
    final GymGallery stored = await _galleryStore.read(gymId);
    _galleryCache[gymId] = stored;
    return stored;
  }

  @override
  Future<void> saveGymGallery(String gymId, GymGallery gallery) async {
    await _galleryStore.write(gymId, gallery);
    _galleryCache[gymId] = gallery;
  }

  @override
  Future<GymAnalytics> gymAnalytics(String gymId) async {
    final DateTime now = DateTime.now();
    final List<Booking> rows = <Booking>[
      for (final Booking b in _bookings)
        if (b.gymId == gymId && b.status == BookingStatus.confirmed) b,
    ];

    // Active: the period has started and its last usable day has not passed.
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<Booking> active = <Booking>[
      for (final Booking b in rows)
        if (!b.startDate.isAfter(now) && !b.endsOn.isBefore(today)) b,
    ];
    final int endingSoon = active
        .where((Booking b) =>
            !b.endsOn.isAfter(today.add(const Duration(days: 7))))
        .length;

    // Growth: one bar per month for the last six, counting a member only in
    // the month he first joined this gym. A renewal is a period, not a new
    // member, and counting it as one would inflate the bar with the same
    // person twice.
    final Map<String, DateTime> firstPeriod = <String, DateTime>{};
    for (final Booking b in rows) {
      final DateTime? seen = firstPeriod[b.memberId];
      if (seen == null || b.startDate.isBefore(seen)) {
        firstPeriod[b.memberId] = b.startDate;
      }
    }
    final List<GymCount> growth = <GymCount>[];
    for (int back = 5; back >= 0; back--) {
      final DateTime month = DateTime(now.year, now.month - back, 1);
      final int count = firstPeriod.values
          .where((DateTime at) =>
              at.year == month.year && at.month == month.month)
          .length;
      growth.add(GymCount(label: '${month.month}', value: count));
    }

    // Per branch: the members who hold an active period bought at it.
    final Map<String, String> branchNames = <String, String>{};
    for (final Booking b in active) {
      branchNames[b.branchId] = b.branchName;
    }
    final List<GymCount> byBranch = <GymCount>[
      for (final MapEntry<String, String> e in branchNames.entries)
        GymCount(
          label: e.value,
          value: active
              .where((Booking b) => b.branchId == e.key)
              .map((Booking b) => b.memberId)
              .toSet()
              .length,
        ),
    ]..sort((GymCount a, GymCount b) => b.value.compareTo(a.value));

    // Who came back, and who let it run out: counted per member, from the
    // periods he actually holds at this gym.
    final Map<String, List<Booking>> byMember = <String, List<Booking>>{};
    for (final Booking b in rows) {
      byMember.putIfAbsent(b.memberId, () => <Booking>[]).add(b);
    }
    int renewed = 0;
    int lapsed = 0;
    byMember.forEach((String memberId, List<Booking> periods) {
      if (periods.length > 1) {
        renewed++;
      }
      final bool anyActive = periods.any((Booking b) =>
          !b.startDate.isAfter(now) && !b.endsOn.isBefore(today));
      final bool allEnded = periods.every((Booking b) => b.endsOn.isBefore(today));
      if (!anyActive && allEnded) {
        lapsed++;
      }
    });

    return _respond<GymAnalytics>(GymAnalytics(
      gymId: gymId,
      asOf: now,
      activeMembers: active.map((Booking b) => b.memberId).toSet().length,
      endingSoon: endingSoon,
      newMembersByMonth: growth,
      membersByBranch: byBranch,
      renewedMembers: renewed,
      lapsedMembers: lapsed,
      checkInsToday:
          _receptionVisits.where((Visit v) => v.gymId == gymId && _isToday(v.startedAt)).length,
      periodsCounted: rows.length,
    ));
  }

  @override
  Future<Uint8List?> gymCover(String gymId) async {
    final GymPhoto? chosen = (await gymGallery(gymId)).cover;
    if (chosen != null) {
      return chosen.bytes;
    }
    // No photo in the gallery yet: the single cover the gym uploaded before it
    // had a gallery, and then the demo photograph, stand in as they did.
    return providerCover(gymId);
  }

  @override
  /// The posts a coach wrote, and whether this member starred them.
  final Map<String, CoachPost> _posts = <String, CoachPost>{
    'post-1': CoachPost(
      id: 'post-1',
      coachId: 'c-ahmed',
      // Demo only: the seed's own pictures, so the post shows what a post with
      // photographs looks like. A real post carries the coach's own upload.
      beforeImage: demoBeforeAsset,
      afterImage: demoAfterAsset,
      caption: 'كريم بدأ معايا 96 كيلو ونسبة دهون 28%. بعد 5 شهور بقى 78 كيلو '
          'ونسبة 14%. تمرين 4 أيام وأكل بسيط قدر يكمل عليه.',
      reactions: <String, int>{'🔥': 9, '💪': 5, '👏': 2},
      at: DateTime(2026, 11, 20),
    ),
  };

  @override
  Future<List<CoachPost>> coachPosts(String coachId) async {
    final List<CoachPost> rows = _posts.values
        .where((CoachPost p) => p.coachId == coachId)
        .toList()
      ..sort((CoachPost a, CoachPost b) =>
          (b.at ?? DateTime(2000)).compareTo(a.at ?? DateTime(2000)));
    return _respond<List<CoachPost>>(rows);
  }

  @override
  Future<CoachPost> reactToPost(String postId, String emoji) async {
    final CoachPost? post = _posts[postId];
    if (post == null) {
      throw StateError('البوست مش موجود');
    }
    if (!CoachPost.choices.contains(emoji)) {
      throw ArgumentError('رد فعل مش معروف');
    }
    final Map<String, int> counts = Map<String, int>.of(post.reactions);
    // One reaction per member: picking again replaces the last one, and
    // picking the same one again takes it back.
    final String? was = post.mine;
    if (was != null) {
      counts[was] = (counts[was] ?? 1) - 1;
      if (counts[was]! <= 0) {
        counts.remove(was);
      }
    }
    final bool takingBack = was == emoji;
    if (!takingBack) {
      counts[emoji] = (counts[emoji] ?? 0) + 1;
    }
    final CoachPost next = post.copyWith(
      reactions: counts,
      mine: takingBack ? null : emoji,
      clearMine: takingBack,
    );
    _posts[postId] = next;
    return _respond<CoachPost>(next);
  }

  Future<List<CoachReview>> coachReviews(String coachId) async {
    final List<CoachReview> rows = await _coachMedia.reviews(coachId);
    rows.sort((CoachReview a, CoachReview b) => b.at.compareTo(a.at));
    return _respond<List<CoachReview>>(rows);
  }

  /// The coaches with the rating recomputed from what members actually left.
  Future<List<Coach>> _withRatings(List<Coach> coaches) async {
    final List<Coach> out = <Coach>[];
    for (final Coach c in coaches) {
      final List<int> stars = await coachRatings(c.id);
      final double average = stars.isEmpty
          ? 0
          : stars.reduce((int a, int b) => a + b) / stars.length;
      out.add(c.withRating(rating: average, reviews: stars.length));
    }
    return out;
  }

  @override
  Future<Coach?> coach(String id) async {
    await _loadProviderState();
    for (final Coach c in _memberFacingCoaches) {
      if (c.id == id) {
        final List<Coach> rated = await _withRatings(<Coach>[c]);
        return _respond<Coach?>(_withProviderText(rated.first));
      }
    }
    return _respond<Coach?>(null);
  }

  /// The words he set on his own page, laid over the seeded record.
  Coach _withProviderText(Coach c) {
    final ProviderText text = _providerTextSync[c.id] ?? const ProviderText();
    if (text.isEmpty) {
      return c;
    }
    return c.copyWithText(
      name: text.name,
      headline: text.headline,
      bio: text.bio,
      tags: text.tags,
    );
  }

  @override
  Future<ProviderText> providerText(String providerId) async {
    final ProviderText text = await _providerText.read(providerId);
    _providerTextSync[providerId] = text;
    return _respond<ProviderText>(text);
  }

  @override
  Future<void> setProviderText(
    String providerId, {
    String? name,
    String? headline,
    String? bio,
  }) async {
    final ProviderText current = await _providerText.read(providerId);
    final ProviderText next = current.merge(ProviderText(
      name: name,
      headline: headline,
      bio: bio,
    ));
    await _providerText.write(providerId, next);
    _providerTextSync[providerId] = next;
    await _respond<void>(null);
  }

  @override
  Future<void> setProviderTags(String providerId, List<String> tags) async {
    final ProviderText current = await _providerText.read(providerId);
    final ProviderText next = current.merge(ProviderText(tags: tags));
    await _providerText.write(providerId, next);
    _providerTextSync[providerId] = next;
    await _respond<void>(null);
  }

  @override
  Future<Member> currentMember() {
    return _respond(_member);
  }

  /// Days a hold has added to the end date, and whether one is running.
  /// The membership's end date, and the pause running on it, if any. Kept as
  /// state so a hold and a resume can be checked against each other.
  DateTime? _endsAt;
  MembershipHold? _hold;

  /// The check-in the home card shows, taken from the newest visit record so
  /// the time it prints is one that already happened.
  RecentVisit? _latestVisit() {
    if (_visits.isEmpty) {
      return null;
    }
    final Visit v = _visits.reduce(
      (Visit a, Visit b) => a.startedAt.isAfter(b.startedAt) ? a : b,
    );
    final DateTime at = v.startedAt;
    return RecentVisit(
      gymName: v.gymName,
      timeLabel: '${relativeDay(at)} ${clockTime(at)}',
    );
  }

  /// Visits in the current calendar month, counted from the same visit
  /// records the history screen lists, so home and history never disagree.
  int _visitsThisMonth() {
    final DateTime now = DateTime.now();
    return _visits
        .where((Visit v) =>
            v.startedAt.year == now.year && v.startedAt.month == now.month)
        .length;
  }

  /// One membership per account. A member with no purchase has none: the
  /// seeded fixture only stands in when no account is active (previews, tests).
  final Map<String, Membership> _membershipsByMember = <String, Membership>{};

  /// What members left on gyms, and the periods they actually held. Both are
  /// local until there is a server; the rating rule reads them together.
  final GymRatingStore _gymRatings;
  final SubscriptionStore _subscriptions;

  /// Every notice the app raises goes through here: locally today, and to a
  /// remote sender once one exists.
  final NoticeDispatcher _dispatcher;

  /// One fix from the device when the member agrees to location. No device in
  /// tests, so a test that wants a position passes one.
  final DeviceLocation _deviceLocation;

  /// The platform owner's commission, and the numbers a charge divides by.
  final PlatformFeesStore _fees;
  final BranchEditsStore _branchEdits;

  PlatformFees? _feesCache;

  /// The day the current membership started. Null means the demo record's own
  /// twenty-five days ago. This is the seam a test or a preview uses to stand
  /// inside the first day, where ending the subscription is offered, without
  /// waiting a day for the card to get there.
  DateTime? membershipStartedAt;

  Membership _currentMembership(String memberId) {
    final DateTime now = DateTime.now();
    final DateTime endsAt = _endsAt ??= now.add(const Duration(days: 20));
    return Membership(
      id: 'MS-2026-1201',
      memberId: memberId,
      gymId: 'iron-house',
      planId: 'm',
      planName: 'شهري',
      status:
          _hold != null ? MembershipStatus.frozen : MembershipStatus.expiring,
      startedAt: membershipStartedAt ?? now.subtract(const Duration(days: 25)),
      endsAt: endsAt,
      visits: _visitsThisMonth(),
      paid: 2000,
      hold: _hold,
    );
  }

  @override
  Future<Membership?> membership(String memberId) async {
    // The gym writes the membership at the desk, so the database is the
    // record and this phone's copy is the fallback. A member on a second
    // phone sees the membership he actually has, not an empty card.
    final FirestoreMembershipReader? reader = _membershipReader;
    if (reader != null && memberId.isNotEmpty) {
      try {
        final Membership? real = await reader.load(memberId);
        if (real != null) {
          return _respond<Membership?>(real);
        }
      } on Object {
        // A refused or failed read is not a member without a membership.
      }
    }
    final Membership? own = _membershipsByMember[memberId];
    if (own != null) return _respond<Membership?>(own);
    if (_activeEmail == null) {
      return _respond<Membership?>(_currentMembership(memberId));
    }
    return _respond<Membership?>(null);
  }

  @override
  Future<Membership> holdMembership({
    required String membershipId,
    required DateTime start,
    required int days,
  }) async {
    final DateTime now = DateTime.now();
    final Membership current = _currentMembership(_member.id);
    // Freeze what is left today. The end date does not move here: the paused
    // days are given back when the member resumes, not banked up front.
    _hold = MembershipHold(
      frozenAt: now,
      remainingDays: current.daysLeft,
      days: days,
    );
    return _respond<Membership>(_currentMembership(_member.id));
  }

  @override
  Future<Membership> resumeMembership({required String membershipId}) async {
    final MembershipHold? h = _hold;
    if (h != null) {
      final DateTime now = DateTime.now();
      // Exactly what was left when the pause started, counted from now.
      _endsAt = now.add(Duration(days: h.remainingAt(now)));
      _hold = null;
    }
    return _respond<Membership>(_currentMembership(_member.id));
  }

  @override
  Future<Membership> endMembership({required String membershipId}) async {
    final DateTime now = DateTime.now();
    // Ending it early is a cancellation, not a finished period, so the record
    // is marked and the rating rule refuses it later.
    await _subscriptions.cancelNewest(
        _member.id, _currentMembership(_member.id).gymId, now);
    _endsAt = now;
    _hold = null;
    return _respond<Membership>(_currentMembership(_member.id));
  }

  @override
  Future<List<Member>> gymMembers(String gymId) {
    return _respond(<Member>[_member]);
  }

  @override
  Future<Membership> subscribe({
    required String gymId,
    required String planId,
  }) async {
    final Plan plan = _plans.firstWhere(
      (Plan p) => p.id == planId,
      orElse: () => _plans[2],
    );
    final Gym? gym = await this.gym(gymId);
    final int price = plan.priceFor(
      GymPrices(
        dayPrice: gym?.dayPrice ?? 0,
        monthPrice: gym?.monthPrice ?? 0,
      ),
    );
    final DateTime startedAt = DateTime.now();
    final DateTime endsAt = startedAt.add(Duration(days: plan.days));
    await _subscriptions.add(MemberSubscription(
      memberId: _member.id,
      gymId: gymId,
      gymName: gym?.name ?? '',
      startedAt: startedAt,
      endsAt: endsAt,
    ));
    final Membership bought = Membership(
      id: 'MS-${DateTime.now().millisecondsSinceEpoch}',
      memberId: _member.id,
      gymId: gymId,
      planId: plan.id,
      planName: plan.name,
      status: MembershipStatus.active,
      startedAt: startedAt,
      endsAt: endsAt,
      visits: 0,
      paid: price,
    );
    // Buying a membership is what makes him a member: the record the card
    // reads and the period he paid for are the same dates, from the same two
    // values. It used to write the purchase and leave the card on the demo
    // membership, so one screen showed a membership ending on one day and the
    // purchase that created it ending on another.
    _membershipsByMember[_member.id] = bought;
    return bought;
  }

  /// The gym's own words over the listed ones, and its own place when it set
  /// one. A branch it never touched comes back exactly as it was listed.
  static GymBranch _withEdits(GymBranch b, BranchEdits? e) {
    if (e == null) {
      return b;
    }
    return GymBranch(
      id: b.id,
      name: e.name ?? b.name,
      address: e.address ?? b.address,
      area: b.area,
      distanceKm: b.distanceKm,
      opensAt: b.opensAt,
      closesAt: b.closesAt,
      openNow: b.openNow,
      capacity: b.capacity,
      insideNow: b.insideNow,
      phone: e.phone ?? b.phone,
      womenHours: b.womenHours,
      lat: e.lat ?? b.lat,
      lng: e.lng ?? b.lng,
    );
  }

  @override
  Future<GymProfile> gymProfile(String gymId,
      {bool includeClosed = false}) async {
    await _loadProviderState();
    final Gym? gym = await this.gym(gymId);
    final Gym fallback = gym ?? _gyms.first;
    final Map<String, BranchHours> hours = await _hoursFor(fallback.id);
    final Map<String, BranchEdits> edits = await _branchEdits.read();
    final ProviderText text =
        _providerTextSync[fallback.id] ?? const ProviderText();
    final List<GymBranch> branches = <GymBranch>[
      for (final GymBranch b in _branches[fallback.id] ?? const <GymBranch>[])
        if (includeClosed || !(_branchClosed[b.id] ?? false))
          // A branch the gym set hours for shows the gym's own window; one it
          // never touched keeps the hours it was listed with.
          if (hours[b.id] case final BranchHours h)
            _withEdits(
              b.copyWithHours(
                opensAt: BranchHours.hourLabel(h.menOpen),
                closesAt: BranchHours.hourLabel(h.menClose),
                womenHours: h.hasWomen ? h.womenLabel : '',
              ),
              edits[b.id],
            )
          else
            _withEdits(b, edits[b.id]),
    ];
    // What the gym says it has, in the order the app draws them.
    final List<String> amenityIds = await _amenityIds(fallback.id);
    final List<Amenity> amenities = <Amenity>[
      for (final Amenity a in _amenityCatalogue)
        if (amenityIds.contains(a.id)) a,
    ];
    final GymProfile listed = GymProfile(
      gym: fallback,
      // Prose, not chips: the middot that separates specialties on a tile
      // reads as a full stop inside a sentence, so the sentence uses commas
      // and the tile keeps its middots.
      about:
          '${fallback.name} جيم في ${branches.isEmpty ? _area : branches.first.area} '
          'متخصص في ${fallback.specialties.replaceAll(' · ', '، ')}. '
          'الفروع مفتوحة كل يوم، '
          'والاشتراك من التطبيق بيضمنلك مكان في الفرع اللي تختاره.',
      branches: branches,
      amenities: amenities,
      policies: const <String>[
        'الاشتراك بيبدأ من يوم التأكيد، من غير ميعاد ولا اختيار وقت.',
        'الكود بيتعرض في الاستقبال أو على البوابة.',
        'الدفع في الجيم كاش أو كارت في الاستقبال.',
      ],
    );
    // The words the gym set on its own page, over the listed ones.
    return _respond(
      listed.copyWithText(
        name: text.name,
        specialties: text.headline,
        about: text.bio,
      ),
    );
  }

  final GymOfferStore _gymOfferStore = GymOfferStore();

  /// True only while the platform owner has the gym's offers switch on.
  Future<bool> _offersGranted(String providerId) =>
      _grantOn(providerId, 'offers');

  /// The managed-provider id behind a screen's provider id.
  ///
  /// A dashboard is opened by the account's own id ('c-ahmed', 'iron-house'),
  /// while the owner's switches live on the managed provider ('p-ahmed',
  /// 'p-iron'). One map, so a grant is never looked up under the wrong key.
  String _managedIdFor(String providerId) {
    switch (providerId) {
      case 'c-ahmed':
        return 'p-ahmed';
      case 'n-sara':
        return 'p-sara';
      case 'iron-house':
        return 'p-iron';
      case 'vita-sport':
        return 'p-vita';
      case 'elite-gym':
        return 'p-elite';
      default:
        return providerId;
    }
  }

  Future<bool> _grantOn(String providerId, String key) async {
    await _loadProviderState();
    final String managed = _managedIdFor(providerId);
    return _managedProviders
        .where((ManagedProvider p) =>
            p.id == managed || _gymIdForProvider(p) == providerId)
        .any((ManagedProvider p) => p.grantOn(key));
  }

  @override
  Future<List<GymOffer>> gymOffers(String gymId) => providerOffers(gymId);

  /// The offers written in this session, per provider. Home reads this rather
  /// than device storage, so a storage read can never hold the member's feed.
  final Map<String, List<GymOffer>> _offerCache = <String, List<GymOffer>>{};

  int _offerSeq = 0;

  final GymPricesStore _pricesStore = GymPricesStore();

  final GymAmenitiesStore _amenitiesStore = GymAmenitiesStore();

  final BranchHoursStore _hoursStore = BranchHoursStore();

  final BranchGrantsStore _branchGrantsStore = BranchGrantsStore();

  /// Branch grants written this session, per gym then per branch.
  final Map<String, Map<String, Map<String, bool>>> _branchGrantsCache =
      <String, Map<String, Map<String, bool>>>{};

  Future<Map<String, Map<String, bool>>> _branchGrantsFor(String gymId) async {
    final Map<String, Map<String, bool>>? cached = _branchGrantsCache[gymId];
    if (cached != null) {
      return cached;
    }
    Map<String, Map<String, bool>> rows = <String, Map<String, bool>>{};
    try {
      rows = await _branchGrantsStore
          .read(gymId)
          .timeout(const Duration(milliseconds: 300));
    } on Object {
      rows = <String, Map<String, bool>>{};
    }
    _branchGrantsCache[gymId] = rows;
    return rows;
  }

  @override
  Future<Map<String, Map<String, bool>>> branchGrants(String gymId) async {
    return _respond(await _branchGrantsFor(gymId));
  }

  @override
  Future<Map<String, bool>> setBranchGrant({
    required String gymId,
    required String branchId,
    required String grant,
    required bool enabled,
  }) async {
    // The branch's own switch is the gym's to set, so it needs the branches
    // capability from the owner.
    if (!await _grantOn(gymId, 'branches')) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش إدارة الفروع للجيم ده.');
    }
    final Map<String, Map<String, bool>> all = <String, Map<String, bool>>{
      ...await _branchGrantsFor(gymId),
    };
    final Map<String, bool> rows = <String, bool>{
      ...?all[branchId],
      grant: enabled,
    };
    all[branchId] = rows;
    await _branchGrantsStore.write(gymId, branchId, rows);
    _branchGrantsCache[gymId] = all;
    return _respond(rows);
  }

  @override
  Future<bool> branchCapability({
    required String gymId,
    required String branchId,
    required String grant,
  }) async {
    if (!await _grantOn(gymId, grant)) {
      return _respond<bool>(false);
    }
    final Map<String, Map<String, bool>> all = await _branchGrantsFor(gymId);
    final bool? atBranch = all[branchId]?[grant];
    return _respond<bool>(atBranch ?? true);
  }

  /// Hours a gym wrote this session, per gym then per branch.
  final Map<String, Map<String, BranchHours>> _hoursCache =
      <String, Map<String, BranchHours>>{};

  Future<Map<String, BranchHours>> _hoursFor(String gymId) async {
    final Map<String, BranchHours>? cached = _hoursCache[gymId];
    if (cached != null) {
      return cached;
    }
    Map<String, BranchHours> rows = <String, BranchHours>{};
    try {
      rows = await _hoursStore
          .read(gymId)
          .timeout(const Duration(milliseconds: 300));
    } on Object {
      rows = <String, BranchHours>{};
    }
    _hoursCache[gymId] = rows;
    return rows;
  }

  @override
  Future<List<BranchHours>> branchHours(String gymId) async {
    final Map<String, BranchHours> rows = await _hoursFor(gymId);
    return _respond(rows.values.toList());
  }

  @override
  Future<BranchHours> setBranchHours({
    required String gymId,
    required String branchId,
    required int menOpen,
    required int menClose,
    int? womenOpen,
    int? womenClose,
  }) async {
    if (!await _grantOn(gymId, 'hours')) {
      throw const ProfileFailure(
          'الإدارة لسه ما فتحتش خانة مواعيد العمل للجيم ده.');
    }
    if (menOpen < 0 || menOpen > 1439 || menClose < 0 || menClose > 1440) {
      throw const ProfileFailure(
          'مواعيد الرجال لازم تكون ساعات اليوم من 0 لـ 24.');
    }
    if (menOpen == menClose) {
      throw const ProfileFailure(
          'مواعيد الرجال: الفتح والإغلاق ما ينفعش يبقوا نفس الوقت.');
    }
    final bool womenGiven = womenOpen != null || womenClose != null;
    if (womenGiven && (womenOpen == null || womenClose == null)) {
      throw const ProfileFailure(
          'مواعيد النساء محتاجة وقت فتح ووقت إغلاق مع بعض.');
    }
    if (womenGiven &&
        (womenOpen! < 0 ||
            womenOpen > 1439 ||
            womenClose! < 0 ||
            womenClose > 1440)) {
      throw const ProfileFailure(
          'مواعيد النساء لازم تكون ساعات اليوم من 0 لـ 24.');
    }
    if (womenGiven && womenOpen == womenClose) {
      throw const ProfileFailure(
          'مواعيد النساء: الفتح والإغلاق ما ينفعش يبقوا نفس الوقت.');
    }
    final BranchHours hours = BranchHours(
      branchId: branchId,
      menOpen: menOpen,
      menClose: menClose,
      womenOpen: womenGiven ? womenOpen : null,
      womenClose: womenGiven ? womenClose : null,
    );
    await _hoursStore.write(gymId, hours);
    final Map<String, BranchHours> rows = <String, BranchHours>{
      ...await _hoursFor(gymId),
      branchId: hours,
    };
    _hoursCache[gymId] = rows;
    return _respond(hours);
  }

  /// The amenities a gym wrote this session, per gym id.
  final Map<String, List<String>> _amenitiesCache = <String, List<String>>{};

  /// Every amenity the app can draw. The gym picks from these; a member sees
  /// only the ones its gym says it has.
  static const List<Amenity> _amenityCatalogue = <Amenity>[
    ..._defaultAmenities,
    Amenity(id: 'sauna', label: 'ساونا'),
    Amenity(id: 'pool', label: 'حمام سباحة'),
    Amenity(id: 'cafe', label: 'كافيه'),
    Amenity(id: 'crossfit', label: 'كروس فيت'),
    Amenity(id: 'women', label: 'نسائي فقط'),
    Amenity(id: 'zumba', label: 'زومبا'),
    Amenity(id: 'open24', label: '24 ساعة'),
    Amenity(id: 'towel', label: 'مناشف'),
  ];

  @override
  Future<List<Amenity>> amenityCatalogue() => _respond(_amenityCatalogue);

  @override
  Future<List<Amenity>> gymAmenities(String gymId) async {
    final List<String> ids = await _amenityIds(gymId);
    return _respond(<Amenity>[
      for (final Amenity a in _amenityCatalogue)
        if (ids.contains(a.id)) a,
    ]);
  }

  @override
  Future<List<Amenity>> setGymAmenities({
    required String gymId,
    required List<String> amenityIds,
  }) async {
    if (!await _grantOn(gymId, 'amenities')) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش خانة المرافق للجيم ده.');
    }
    final List<String> known = <String>[
      for (final String id in amenityIds)
        if (_amenityCatalogue.any((Amenity a) => a.id == id)) id,
    ];
    if (known.isEmpty) {
      throw const ProfileFailure('اختار مرفق واحد على الأقل.');
    }
    await _amenitiesStore.write(gymId, known);
    _amenitiesCache[gymId] = known;
    return gymAmenities(gymId);
  }

  /// The amenity ids this gym has: what it wrote, or what it was listed with.
  Future<List<String>> _amenityIds(String gymId) async {
    if (_amenitiesCache.containsKey(gymId)) {
      return _amenitiesCache[gymId]!;
    }
    List<String>? stored;
    try {
      stored = await _amenitiesStore
          .read(gymId)
          .timeout(const Duration(milliseconds: 300));
    } on Object {
      stored = null;
    }
    final List<String> ids = stored ??
        <String>[
          for (final Amenity a in _defaultAmenities)
            if (!(_noClassGyms.contains(gymId) && a.id == 'classes')) a.id,
          ...?_extraAmenities[gymId],
        ];
    _amenitiesCache[gymId] = ids;
    return ids;
  }

  /// The prices a gym set for itself this session, per gym id.
  final Map<String, GymPrices> _priceCache = <String, GymPrices>{};

  /// A gym with the prices it set, or the ones it was listed with.
  Future<Gym> _gymWithOwnPrices(Gym gym) async {
    _priceCache[gym.id] ??= await _readPrices(gym.id) ??
        GymPrices(dayPrice: gym.dayPrice, monthPrice: gym.monthPrice);
    final GymPrices p = _priceCache[gym.id]!;
    return gym.copyWithPrices(dayPrice: p.dayPrice, monthPrice: p.monthPrice);
  }

  Future<GymPrices?> _readPrices(String gymId) async {
    try {
      return await _pricesStore
          .read(gymId)
          .timeout(const Duration(milliseconds: 300));
    } on Object {
      return null;
    }
  }

  /// A live offer written by this gym that prices [listPrice]. The offer names
  /// the price it discounts, so it lands on the plan sold at that price rather
  /// than on a plan chosen for it here.
  GymOffer? _liveOfferFor(String gymId, int listPrice) {
    final DateTime now = DateTime.now();
    for (final GymOffer o in _offerCache[gymId] ?? const <GymOffer>[]) {
      if (o.isExpiredAt(now)) {
        continue;
      }
      if (o.priceBefore == listPrice && o.priceAfter > 0) {
        return o;
      }
    }
    return null;
  }

  @override
  Future<List<GymOffer>> providerOffers(String providerId) async {
    // A read that cannot reach device storage must not hang the screen it is
    // drawn on: an empty list is a truthful answer, and the provider can still
    // write an offer.
    List<GymOffer> offers;
    try {
      offers = await _gymOfferStore.read(providerId);
    } on Object {
      offers = const <GymOffer>[];
    }
    _offerCache[providerId] = offers;
    return _respond<List<GymOffer>>(offers);
  }

  @override
  Future<GymOffer> createGymOffer({
    required String gymId,
    required String title,
    required String subtitle,
    int priceBefore = 0,
    int priceAfter = 0,
    int durationValue = 0,
    OfferDurationUnit durationUnit = OfferDurationUnit.days,
  }) =>
      createProviderOffer(
        providerId: gymId,
        title: title,
        subtitle: subtitle,
        priceBefore: priceBefore,
        priceAfter: priceAfter,
        durationValue: durationValue,
        durationUnit: durationUnit,
      );

  @override
  Future<GymOffer> createProviderOffer({
    required String providerId,
    required String title,
    required String subtitle,
    int priceBefore = 0,
    int priceAfter = 0,
    int durationValue = 0,
    OfferDurationUnit durationUnit = OfferDurationUnit.days,
  }) async {
    if (!await _offersGranted(providerId)) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش خانة العروض للمقدم ده.');
    }
    final String cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const ProfileFailure('اكتب اسم العرض الأول.');
    }
    // A price or a duration the owner has not opened is refused rather than
    // quietly dropped: the provider would otherwise think it was published.
    if ((priceBefore > 0 || priceAfter > 0) &&
        !await _grantOn(providerId, 'prices')) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش خانة الأسعار.');
    }
    if (durationValue > 0 && !await _grantOn(providerId, 'duration')) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش خانة مدة العرض.');
    }
    if (priceBefore > 0 && priceAfter > priceBefore) {
      throw const ProfileFailure('السعر بعد الخصم لازم يبقى أقل من اللي قبله.');
    }
    final GymOffer offer = GymOffer(
      // A counter rides along: the clock alone repeats an id when two offers
      // are written inside the same tick, and two offers sharing an id means
      // removing one removes the other.
      id: 'go-${DateTime.now().microsecondsSinceEpoch}-${++_offerSeq}',
      gymId: providerId,
      title: cleanTitle,
      subtitle: subtitle.trim(),
      createdAt: DateTime.now(),
      priceBefore: priceBefore,
      priceAfter: priceAfter,
      durationValue: durationValue,
      durationUnit: durationUnit,
    );
    await _gymOfferStore.add(offer);
    _offerCache[providerId] = <GymOffer>[
      offer,
      ...?_offerCache[providerId],
    ];
    return _respond<GymOffer>(offer);
  }

  @override
  Future<List<ExpiringMember>> expiringMembers(String providerId) async {
    if (!await _grantOn(providerId, 'expiring')) {
      return _respond<List<ExpiringMember>>(const <ExpiringMember>[]);
    }
    final DateTime now = DateTime.now();
    final DateTime horizon = now.add(const Duration(days: 14));
    final String gymId =
        _managedIdFor(providerId) == 'p-iron' ? 'iron-house' : providerId;
    final List<ExpiringMember> rows = <ExpiringMember>[
      for (final Booking b in _bookings)
        if ((b.gymId == gymId || b.gymId == providerId) &&
            b.endsOn.isAfter(now) &&
            b.endsOn.isBefore(horizon))
          ExpiringMember(
            id: b.memberId,
            name: b.memberName,
            planName: b.planName,
            // The last usable day is the end the member knows; the list shows
            // that day, and its own expiry arithmetic works from it.
            endsAt: b.endsOn.add(const Duration(days: 1)),
          ),
    ];
    rows.sort(
        (ExpiringMember a, ExpiringMember b) => a.endsAt.compareTo(b.endsAt));
    return _respond<List<ExpiringMember>>(
        List<ExpiringMember>.unmodifiable(rows));
  }

  final Map<String, PhotoStore> _providerPhotos = <String, PhotoStore>{};

  PhotoStore _providerPhotoStore(String gymId) => _providerPhotos.putIfAbsent(
        gymId,
        () => PrefsPhotoStore(key: PrefsPhotoStore.keyFor(gymId)),
      );

  @override
  Future<Uint8List?> providerPhoto(String gymId) async {
    try {
      return _respond<Uint8List?>(await _providerPhotoStore(gymId).read());
    } on Object {
      return _respond<Uint8List?>(null);
    }
  }

  @override
  Future<void> setProviderPhoto(String gymId, Uint8List? bytes) async {
    if (!await _grantOn(gymId, 'photo')) {
      throw const ProfileFailure(
          'الإدارة لسه ما فتحتش خانة صورة البروفايل للمقدم ده.');
    }
    if (bytes == null) {
      await _providerPhotoStore(gymId).clear();
    } else {
      await _providerPhotoStore(gymId).write(bytes);
    }
    await _respond<void>(null);
  }

  @override
  Future<void> removeGymOffer({
    required String gymId,
    required String offerId,
  }) =>
      removeProviderOffer(providerId: gymId, offerId: offerId);

  @override
  Future<void> removeProviderOffer({
    required String providerId,
    required String offerId,
  }) async {
    if (!await _offersGranted(providerId)) {
      throw const ProfileFailure('الإدارة لسه ما فتحتش خانة العروض للمقدم ده.');
    }
    await _gymOfferStore.remove(providerId, offerId);
    _offerCache[providerId] = <GymOffer>[
      for (final GymOffer o in _offerCache[providerId] ?? const <GymOffer>[])
        if (o.id != offerId) o,
    ];
    await _respond<void>(null);
  }

  @override
  Future<List<PlanOffer>> planOffers(String gymId) async {
    final Gym? gym = await this.gym(gymId);
    if (gym == null) {
      return _respond<List<PlanOffer>>(const <PlanOffer>[]);
    }
    // A gym on the database sells what its own documents say. When it has
    // written none, it sells none: filling the gap with the seeded four would
    // put a price on a plan the gym never offered.
    final GymPlansSource? source = _plansSource;
    if (source != null) {
      final List<PlanOffer> real = await source.offers(gymId);
      return _respond<List<PlanOffer>>(real);
    }
    final GymPrices prices = GymPrices(
      dayPrice: gym.dayPrice,
      monthPrice: gym.monthPrice,
    );
    // `gym()` already carries the prices the gym set for itself.
    await providerOffers(gymId);
    final List<PlanOffer> offers = <PlanOffer>[
      for (final Plan plan in _plans)
        if (_liveOfferFor(gymId, plan.priceFor(prices)) case final GymOffer o)
          PlanOffer(
            plan: plan,
            price: o.priceAfter,
            listPrice: o.priceBefore,
            badge: 'عرض الجيم',
            note: '${o.title} · ${_planNote(plan, prices)}',
          )
        else
          PlanOffer(
            plan: plan,
            price: plan.priceFor(prices),
            badge: _planBadge(plan.period),
            note: _planNote(plan, prices),
          ),
    ];
    return _respond(offers);
  }

  @override
  Future<List<PlanOffer>> gymPlanEditor(String gymId) async {
    final GymPlansSource? source = _plansSource;
    if (source == null) {
      return _respond<List<PlanOffer>>(const <PlanOffer>[]);
    }
    return _respond<List<PlanOffer>>(await source.offers(gymId));
  }

  @override
  Future<PlanOffer> saveGymPlan({
    required String gymId,
    required PlanOffer offer,
  }) async {
    final GymPlansSource? source = _plansSource;
    if (source == null) {
      // A plan saved into this device's memory is a price no member can see.
      // The editor is not offered a pretend save.
      throw const ProfileFailure(
          'الخطط بتتحفظ على السيرفر، والتطبيق ده مش متوصل بقاعدة بيانات.');
    }
    // Who may write is the server's rule: `gyms/{gymId}/plans` is writable by
    // the gym's owner and the platform admin, and by nobody else. The screen is
    // behind the gym's own «الخطط» permission; the write is behind the rule.
    await source.save(gymId, offer);
    return _respond<PlanOffer>(offer);
  }

  @override
  Future<void> deleteGymPlan({
    required String gymId,
    required String planId,
  }) async {
    final GymPlansSource? source = _plansSource;
    if (source == null) {
      throw const ProfileFailure(
          'الخطط بتتحفظ على السيرفر، والتطبيق ده مش متوصل بقاعدة بيانات.');
    }
    await source.remove(gymId, planId);
    await _respond<void>(null);
  }

  String _planBadge(PlanPeriod period) {
    switch (period) {
      case PlanPeriod.daily:
        return 'للتجربة';
      case PlanPeriod.halfMonth:
        return '';
      case PlanPeriod.monthly:
        return 'الأكثر طلبًا';
      case PlanPeriod.yearly:
        return 'أوفر سعر';
    }
  }

  String _planNote(Plan plan, GymPrices prices) {
    switch (plan.period) {
      case PlanPeriod.daily:
        return 'يوم واحد بس، من غير التزام';
      case PlanPeriod.halfMonth:
        return 'مناسب لو بتبدأ';
      case PlanPeriod.monthly:
        return 'الشهر الكامل بكل حاجة';
      case PlanPeriod.yearly:
        final int monthlyTotal = prices.monthPrice * 12;
        final int yearly = plan.priceFor(prices);
        return 'بتوفّر ${monthlyTotal - yearly} ج.م عن الدفع الشهري';
    }
  }

  @override
  Future<List<StartDateOption>> startDates({
    required String gymId,
    required String branchId,
    required String planId,
  }) {
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final List<StartDateOption> dates = <StartDateOption>[
      for (int i = 0; i < 10; i++)
        StartDateOption(
          date: today.add(Duration(days: i)),
          // Deterministic, so screenshots and demos look the same every run.
          spotsLeft: i == 4 ? 0 : ((i * 5 + 3) % 12) + 1,
        ),
    ];
    return _respond(dates);
  }

  @override
  Future<Booking> createBooking(BookingRequest request) async {
    // The same rule the screen enforces, in the data layer: a free account may
    // find a gym and read its page, and it may not subscribe to it.
    final Entitlements ent = await entitlements();
    if (!ent.allowsEnforced(Feature.booking)) {
      throw StateError('الاشتراك في الجيم محتاج الخطة المدفوعة.');
    }
    final Member bookingMember = _member;
    final Gym? gym = await this.gym(request.gymId);
    final GymProfile profile = await gymProfile(request.gymId);
    GymBranch? branch;
    for (final GymBranch b in profile.branches) {
      if (b.id == request.branchId) {
        branch = b;
      }
    }
    if (_branchClosed[request.branchId] ?? false) {
      throw const GroupNotice('الفرع ده مقفول، اختار فرع تاني من نفس الجيم.');
    }
    Plan? plan;
    for (final Plan p in _plans) {
      if (p.id == request.planId) {
        plan = p;
      }
    }
    final Plan chosen = plan ?? _plans[2];
    final Gym chosenGym = gym ?? _gyms.first;
    final int listPrice = chosen.priceFor(
      GymPrices(
        dayPrice: chosenGym.dayPrice,
        monthPrice: chosenGym.monthPrice,
      ),
    );
    // The member pays what the gym's live offer says, not the list price.
    await providerOffers(chosenGym.id);
    final int listOrOffer =
        _liveOfferFor(chosenGym.id, listPrice)?.priceAfter ?? listPrice;
    // A code the gym wrote for itself comes off the price the member saw. The
    // store already refused a spent code, so this is only the arithmetic, and
    // it can never take the price below zero.
    final int discount = request.discountEgp <= 0
        ? 0
        : (request.discountEgp > listOrOffer ? listOrOffer : request.discountEgp);
    final int price = listOrOffer - discount;
    final DateTime start = DateTime(
      request.startDate.year,
      request.startDate.month,
      request.startDate.day,
    );
    // A confirmed subscription is the membership: it starts on the day it was
    // confirmed and leaves an existing paid membership alone.
    final bool newMembership = !_membershipsByMember.containsKey(bookingMember.id);
    _membershipsByMember.putIfAbsent(
      bookingMember.id,
      () => Membership(
        id: 'MS-${DateTime.now().microsecondsSinceEpoch}',
        memberId: bookingMember.id,
        gymId: chosenGym.id,
        planId: chosen.id,
        planName: chosen.name,
        status: MembershipStatus.active,
        startedAt: start,
        endsAt: start.add(Duration(days: chosen.days)),
        visits: 0,
        paid: price,
      ),
    );
    if (newMembership) {
      // The period he paid for, so the rating rule can see it later.
      await _subscriptions.add(MemberSubscription(
        memberId: bookingMember.id,
        gymId: chosenGym.id,
        gymName: chosenGym.name,
        startedAt: start,
        endsAt: start.add(Duration(days: chosen.days)),
      ));
    }
    final int serial = _bookings.length + 4822;
    final Booking booking = Booking(
      id: 'BK-${DateTime.now().microsecondsSinceEpoch}',
      code: 'GR-$serial-${(start.day * 7 + 11).toString().padLeft(2, '0')}',
      memberId: bookingMember.id,
      memberName: bookingMember.name,
      gymId: chosenGym.id,
      gymName: chosenGym.name,
      branchId: branch?.id ?? request.branchId,
      branchName: branch?.name ?? '',
      planId: chosen.id,
      planName: chosen.name,
      startDate: start,
      endsAt: start.add(Duration(days: chosen.days)),
      amount: price,
      paymentMethod: request.paymentMethod,
      status: BookingStatus.confirmed,
      createdAt: DateTime.now(),
      discountEgp: discount,
      couponCode: normalizeCouponCode(request.couponCode),
      cardLast4: request.cardLast4,
      // The split the gateway produced, stored as it was. A booking paid at
      // the gym carries none, because nothing was charged.
      split: request.split,
    );
    // The booking is written where it will still be tomorrow before the member
    // is told it exists: a confirmation that outlives its record is the worst
    // kind of receipt. A failed write reaches the caller and the screen says
    // the booking did not go through.
    final BookingsSource? source = _bookingsSource;
    if (source != null) {
      await source.create(booking);
    }
    _bookings.insert(0, booking);
    await _bookingNotice(booking, canceled: false);
    return _respond(booking);
  }

  // ---- Sponsored ads -----------------------------------------------------
  //
  // Seeded with two so the member-facing half can be walked: one running, one
  // the platform ended early. The gym's create screen and the admin's activate
  // screen write through the same three methods below.

  final List<SponsoredAd> _ads = <SponsoredAd>[
    SponsoredAd(
      id: 'AD-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'أسبوع مجاني لأول 20 مشترك',
      offer: 'اشترك شهر وابدأ من أول يوم، والأسبوع الأول علينا.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 6)),
      endsAt: DateTime.now().add(const Duration(days: 24)),
      active: true,
      placement: AdPlacement.top,
      priceNew: 2000,
      priceOld: 2400,
      rotationSeconds: 5,
    ),
    SponsoredAd(
      id: 'AD-2',
      gymId: 'elite-gym',
      gymName: 'جيم النخبة',
      headline: 'عرض الشهر: شهرين بسعر شهر',
      offer: 'العرض لحد آخر الشهر ومحدود لعدد.',
      target: AdTarget.external,
      targetRef: 'https://example.com/elite-offer',
      startsAt: DateTime.now().subtract(const Duration(days: 40)),
      endsAt: DateTime.now().add(const Duration(days: 20)),
      active: true,
      endedEarly: true,
      placement: AdPlacement.middle,
    ),
    // One sample per remaining placement, so all four slots have something to
    // render in the demo and the admin's preview has more than one card.
    SponsoredAd(
      id: 'AD-3',
      gymId: 'body-lab',
      gymName: 'بادي لاب',
      headline: 'أول حصة مجانًا',
      offer: 'مدينة نصر · للتجربة قبل الاشتراك.',
      target: AdTarget.gym,
      targetRef: 'body-lab',
      startsAt: DateTime.now().subtract(const Duration(days: 2)),
      endsAt: DateTime.now().add(const Duration(days: 12)),
      active: true,
      placement: AdPlacement.end,
      countdownEndsAt: DateTime.now().add(const Duration(hours: 40)),
      countdownInHours: true,
      rotationSeconds: 4,
    ),
    SponsoredAd(
      id: 'AD-4',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'خصم 20% على أول شهر',
      offer: 'العرض لآخر الشهر.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 1)),
      endsAt: DateTime.now().add(const Duration(days: 9)),
      active: true,
      placement: AdPlacement.popup,
      rotationSeconds: 6,
    ),
  ];

  @override
  Future<List<SponsoredAd>> ads({String? gymId}) {
    final DateTime now = DateTime.now();
    final List<SponsoredAd> out = _ads
        .where((SponsoredAd a) => gymId == null || a.gymId == gymId)
        .where((SponsoredAd a) => gymId != null || a.isLiveAt(now))
        .toList()
      ..sort(
          (SponsoredAd a, SponsoredAd b) => b.startsAt.compareTo(a.startsAt));
    return _respond(out);
  }

  @override
  Future<List<SponsoredAd>> allAds() {
    final List<SponsoredAd> out = List<SponsoredAd>.of(_ads)
      ..sort(
          (SponsoredAd a, SponsoredAd b) => b.startsAt.compareTo(a.startsAt));
    return _respond(out);
  }

  @override
  Future<SponsoredAd> createAd({
    required String gymId,
    required String headline,
    required String offer,
    required AdTarget target,
    required String targetRef,
    String imageUrl = '',
  }) async {
    await _loadProviderState();
    // The action boundary, not just the button: a gym whose offers the owner
    // has switched off cannot write one even if something else calls this.
    final bool offersOpen = _managedProviders
        .where((ManagedProvider p) => _gymIdForProvider(p) == gymId)
        .any((ManagedProvider p) => p.grantOn('offers'));
    if (_managedProviders
            .any((ManagedProvider p) => _gymIdForProvider(p) == gymId) &&
        !offersOpen) {
      throw const GroupNotice('الإدارة مقفلة العروض للجيم ده.');
    }
    final Gym? gym = await this.gym(gymId);
    final SponsoredAd ad = SponsoredAd(
      id: 'AD-${DateTime.now().millisecondsSinceEpoch}',
      gymId: gymId,
      gymName: gym?.name ?? gymId,
      headline: headline,
      offer: offer,
      target: target,
      targetRef: targetRef,
      startsAt: DateTime.now(),
      endsAt: DateTime.now(),
      imageUrl: imageUrl,
    );
    _ads.insert(0, ad);
    return _respond(ad);
  }

  @override
  Future<SponsoredAd> activateAd({required String adId, int days = 30}) async {
    return _replaceAd(
        adId,
        (SponsoredAd a) => SponsoredAd(
              id: a.id,
              gymId: a.gymId,
              gymName: a.gymName,
              headline: a.headline,
              offer: a.offer,
              target: a.target,
              targetRef: a.targetRef,
              startsAt: DateTime.now(),
              endsAt: DateTime.now().add(Duration(days: days)),
              active: true,
              endedEarly: false,
              imageUrl: a.imageUrl,
            ));
  }

  @override
  Future<SponsoredAd> endAd(String adId) async {
    return _replaceAd(
        adId,
        (SponsoredAd a) => SponsoredAd(
              id: a.id,
              gymId: a.gymId,
              gymName: a.gymName,
              headline: a.headline,
              offer: a.offer,
              target: a.target,
              targetRef: a.targetRef,
              startsAt: a.startsAt,
              endsAt: a.endsAt,
              active: a.active,
              endedEarly: true,
              imageUrl: a.imageUrl,
            ));
  }

  Future<SponsoredAd> _replaceAd(
    String adId,
    SponsoredAd Function(SponsoredAd) change,
  ) async {
    final int index = _ads.indexWhere((SponsoredAd a) => a.id == adId);
    if (index < 0) {
      throw StateError('مفيش إعلان بالمعرف ده');
    }
    final SponsoredAd updated = change(_ads[index]);
    _ads[index] = updated;
    _noticeChanges.add(const NoticeScope(NoticeRole.admin, 'platform').key);
    _noticeChanges.add(NoticeScope(NoticeRole.gym, updated.gymId).key);
    return _respond(updated);
  }

  @override
  Future<Member> setHomeGym({
    required String memberId,
    required String gymId,
  }) async {
    final Gym? chosen = await gym(gymId);
    if (chosen == null) {
      throw StateError('مفيش جيم بالمعرف ده');
    }
    _member = _member.copyWith(homeGymId: chosen.id);
    await _saveMember();
    return _respond(_member);
  }

  @override
  Future<Member> clearHomeGym({required String memberId}) async {
    _member = _member.copyWith(homeGymId: '');
    await _saveMember();
    return _respond(_member);
  }

  @override
  Future<List<Booking>> bookings(String memberId) async {
    final BookingsSource? source = _bookingsSource;
    if (source != null) {
      final List<Booking> stored = await source.forMember(memberId);
      stored.sort((Booking a, Booking b) => a.startDate.compareTo(b.startDate));
      return _respond(stored);
    }
    final List<Booking> mine =
        _bookings.where((Booking b) => b.memberId == memberId).toList();
    mine.sort((Booking a, Booking b) => a.startDate.compareTo(b.startDate));
    return _respond(mine);
  }

  @override
  Future<Booking> cancelBooking(String bookingId) async {
    final BookingsSource? source = _bookingsSource;
    final Booking? stored = source == null
        ? null
        : (await source.forMember(_member.id))
            .where((Booking b) => b.id == bookingId)
            .firstOrNull;
    final int index = _bookings.indexWhere((Booking b) => b.id == bookingId);
    if (source != null) {
      if (stored == null) {
        throw StateError('Unknown booking $bookingId');
      }
      if (stored.status == BookingStatus.canceled) {
        return stored;
      }
      final Booking canceled = await source.cancel(stored);
      if (index >= 0) {
        _bookings[index] = canceled;
      }
      await _bookingNotice(canceled, canceled: true);
      return _respond(canceled);
    }
    if (index < 0) {
      throw StateError('Unknown booking $bookingId');
    }
    final Booking current = _bookings[index];
    if (current.memberId != _member.id)
      throw StateError('الاشتراك ده مش للحساب ده.');
    if (current.status == BookingStatus.canceled) return current;
    final Booking canceled = Booking(
      id: current.id,
      code: current.code,
      memberId: current.memberId,
      memberName: current.memberName,
      gymId: current.gymId,
      gymName: current.gymName,
      branchId: current.branchId,
      branchName: current.branchName,
      planId: current.planId,
      planName: current.planName,
      startDate: current.startDate,
      endsAt: current.endsOn.add(const Duration(days: 1)),
      amount: current.amount,
      paymentMethod: current.paymentMethod,
      status: BookingStatus.canceled,
      createdAt: current.createdAt,
      cardLast4: current.cardLast4,
      split: current.split,
    );
    _bookings[index] = canceled;
    await _bookingNotice(canceled, canceled: true);
    return _respond(canceled);
  }

  List<Gym> _applyQuery(List<Gym> source, GymQuery q) {
    final String term = q.search.trim();
    return source.where((Gym g) {
      // The shared Arabic normaliser: أ إ آ and ا are the same letter here, and
      // so are ى and ي, ة and ه.
      if (term.isNotEmpty &&
          !arabicMatches(g.name, term) &&
          !arabicMatches(g.specialties, term)) {
        return false;
      }
      if (q.maxMonthPrice != null && g.monthPrice > q.maxMonthPrice!) {
        return false;
      }
      if (q.maxKm != null && g.distanceKm > q.maxKm!) {
        return false;
      }
      if (q.trainerOnly && !g.hasTrainer) {
        return false;
      }
      if (q.womenOnly && !g.womenOnly) {
        return false;
      }
      if (q.openNowOnly && !g.openNow) {
        return false;
      }
      if (q.minRating != null && g.rating < q.minRating!) {
        return false;
      }
      if (q.favouritesOnly && !q.favouriteIds.contains(g.id)) {
        return false;
      }
      return true;
    }).toList(growable: false);
  }

  /// Visits the member actually made. Ratings live here too, so the history
  /// screen and the rating screen see the same record.
  /// A visit [daysAgo] days back at a fixed clock time, so the seeded history
  /// stays this week's history instead of freezing to one calendar date.
  static DateTime _visitAt(int daysAgo, int hour, int minute) {
    final DateTime now = DateTime.now();
    return DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
  }

  /// Visits belong to the member who recorded them. The seeded ones are the
  /// demo member's own history; a new account starts with none, so home
  /// never shows him a gym he has not walked into.
  final Map<String, List<Visit>> _visitsByMember = <String, List<Visit>>{
    'GR-4821-77': <Visit>[
      Visit(
        id: 'v1',
        gymId: 'iron-house',
        gymName: 'أيرون هاوس',
        startedAt: _visitAt(1, 18, 40),
        minutes: 65,
      ),
      Visit(
        id: 'v2',
        gymId: 'iron-house',
        gymName: 'أيرون هاوس',
        startedAt: _visitAt(2, 7, 15),
        minutes: 50,
        rating: 4,
        note: 'الجهاز اللي في الدور التاني كان مشغول.',
      ),
      Visit(
        id: 'v3',
        gymId: 'gold-gym',
        gymName: 'جولد جيم',
        startedAt: _visitAt(6, 19, 30),
        minutes: 75,
        rating: 5,
      ),
      Visit(
        id: 'v4',
        gymId: 'iron-house',
        gymName: 'أيرون هاوس',
        startedAt: _visitAt(8, 8, 0),
        minutes: 45,
      ),
      Visit(
        id: 'v5',
        gymId: 'pulse',
        gymName: 'بالس فيتنس',
        startedAt: _visitAt(11, 20, 10),
        minutes: 60,
        rating: 3,
      ),
      Visit(
        id: 'v6',
        gymId: 'iron-house',
        gymName: 'أيرون هاوس',
        startedAt: _visitAt(14, 7, 30),
        minutes: 55,
        rating: 4,
      ),
    ],
  };

  List<Visit> get _visits =>
      _visitsByMember.putIfAbsent(_member.id, () => <Visit>[]);

  @override
  Future<List<Visit>> visits(String memberId) async =>
      _respond(List<Visit>.unmodifiable(_visits));

  /// Check-ins recorded at the door in this session. The gym's footfall is the
  /// seeded day plus these, so a member checking in moves the gym's number.
  bool _isToday(DateTime time) {
    final now = DateTime.now();
    return now.year == time.year &&
        now.month == time.month &&
        now.day == time.day;
  }

  final List<Visit> _receptionVisits = <Visit>[];
  final Map<String, Visit> _lastDoorVisit = <String, Visit>{};

  String _digits(String value) => value.runes.map((code) {
        for (final start in <int>[0x30, 0x660, 0x6f0]) {
          if (code >= start && code < start + 10) return '${code - start}';
        }
        return '';
      }).join();

  String _doorStatus(Booking b, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (b.status == BookingStatus.canceled) return 'الاشتراك ملغي';
    if (b.endsOn.isBefore(today) || b.status == BookingStatus.completed)
      return 'الاشتراك منتهي';
    if (b.startDate.isAfter(now)) return 'الاشتراك لسه مابدأش';
    final previous = _lastDoorVisit[b.id];
    if (previous != null && !previous.startedAt.isBefore(today))
      return 'الدخول متسجل النهاردة';
    return '';
  }

  @override
  Future<List<DoorMember>> findDoorMembers(
      String gymId, String phoneDigits) async {
    final query = _digits(phoneDigits);
    if (query.length < 4) return <DoorMember>[];
    final now = DateTime.now();
    final profiles = <String, Member>{
      for (final m in await _members.membersOnDevice()) m.id: m,
      _member.id: _member
    };
    final results = <DoorMember>[];
    final seen = <String>{};
    final bookings = _bookings.where((b) => b.gymId == gymId).toList();
    bookings.sort((a, b) {
      final validA = _doorStatus(a, now).isEmpty;
      final validB = _doorStatus(b, now).isEmpty;
      if (validA != validB) return validA ? -1 : 1;
      return b.endsOn.compareTo(a.endsOn);
    });
    for (final b in bookings) {
      final m = profiles[b.memberId];
      if (m == null || !seen.add(m.id)) continue;
      final phone = _digits(m.phone);
      if (!phone.contains(query)) continue;
      final status = _doorStatus(b, now);
      results.add(DoorMember(
          id: m.id,
          name: m.name,
          lastDigits: phone.substring(phone.length - 4),
          bookingId: b.id,
          status: status.isEmpty ? 'ينفع يسجّل دخول' : status,
          canCheckIn: status.isEmpty));
    }
    return results;
  }

  @override
  Future<Visit> receptionCheckIn(String gymId, String bookingId) async {
    final b = _bookings
        .where((b) => b.id == bookingId && b.gymId == gymId)
        .firstOrNull;
    if (b == null)
      throw const ProfileFailure('مفيش اشتراك بالرقم ده في الجيم ده.');
    final now = DateTime.now();
    final refusal = _doorStatus(b, now);
    if (refusal.isNotEmpty) throw ProfileFailure(refusal);
    final visit = Visit(
        id: 'door-${now.microsecondsSinceEpoch}',
        gymId: gymId,
        gymName: b.gymName,
        startedAt: now,
        minutes: 0);
    _lastDoorVisit[b.id] = visit;
    _receptionVisits.insert(0, visit);
    if (b.memberId == _member.id) _visits.insert(0, visit);
    return visit;
  }

  @override
  Future<Visit> checkIn(
      {required String gymId, required String gymName}) async {
    final DateTime now = DateTime.now();
    final Visit visit = Visit(
      id: 'v-${now.microsecondsSinceEpoch}',
      gymId: gymId,
      gymName: gymName,
      startedAt: now,
      minutes: 0,
    );
    _visits.insert(0, visit);
    _receptionVisits.insert(0, visit);
    // Then the database, so the visit is still his after a reinstall and on a
    // second phone. A write that fails is not a check-in that failed: he is in
    // the gym either way, and the next check-in tries again.
    try {
      await _visitStore?.record(visit);
    } on Object {
      // The phone keeps the visit.
    }
    return _respond<Visit>(visit);
  }

  @override
  Future<void> rateVisit({
    required String visitId,
    required int stars,
    String note = '',
  }) async {
    final List<Visit> mine = _visits;
    for (int i = 0; i < mine.length; i++) {
      if (mine[i].id == visitId) {
        mine[i] = mine[i].copyWith(rating: stars, note: note);
      }
    }
    await _respond<void>(null);
  }

  // ---- The platform's commission -----------------------------------------
  //
  // One row the owner edits, read by every charge so a gym, a coach and a
  // nutritionist are all divided by the same numbers.

  PlatformSettings? _settingsCache;

  @override
  Future<PlatformSettings> platformSettings() async {
    final PlatformSettings saved =
        _settingsCache ?? await _fees.read() ?? const PlatformSettings();
    _settingsCache = saved;
    return _respond<PlatformSettings>(saved);
  }

  @override
  Future<PlatformFees> platformFees() async {
    final PlatformSettings settings = await platformSettings();
    final PlatformFees fees = settings.fees;
    _feesCache = fees;
    return _respond<PlatformFees>(fees);
  }

  @override
  Future<PlatformFees> setPlatformFees({
    required int fixed,
    required double percent,
  }) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('عمولة المنصة بيحددها صاحب المنصة.');
    }
    if (fixed < 0 || percent < 0) {
      throw ArgumentError('العمولة مش بالسالب');
    }
    final PlatformFees fees = PlatformFees(
      commissionFixed: fixed,
      commissionPercent: percent,
      isConfigured: true,
    );
    final PlatformSettings current = await platformSettings();
    final PlatformSettings next = current.copyWith(fees: fees);
    _settingsCache = next;
    _feesCache = fees;
    await _fees.write(next);
    return _respond<PlatformFees>(fees);
  }

  @override
  Future<PlatformSettings> setGymSubscriptionPrice(int price) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('سعر اشتراك الجيم بيحدده صاحب المنصة.');
    }
    if (price < 0) {
      throw ArgumentError('السعر مش بالسالب');
    }
    final PlatformSettings current = await platformSettings();
    final PlatformSettings next = current.copyWith(gymSubscriptionPrice: price);
    _settingsCache = next;
    await _fees.write(next);
    return _respond<PlatformSettings>(next);
  }

  @override
  Future<PlatformSettings> setPlans(List<SubscriptionPlan> plans) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('خطط الاشتراك بيحددها صاحب المنصة.');
    }
    if (plans.any((SubscriptionPlan p) => p.months <= 0 || p.price < 0)) {
      throw ArgumentError('المدة والسعر لازم يكونوا موجبين');
    }
    final PlatformSettings current = await platformSettings();
    final PlatformSettings next = current.copyWith(plans: plans);
    _settingsCache = next;
    await _fees.write(next);
    return _respond<PlatformSettings>(next);
  }

  @override
  Future<PlatformSettings> setFreePeriod({
    required int days,
    required bool openEnded,
  }) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('مدة الفترة المجانية بيحددها صاحب المنصة.');
    }
    if (days < 0) {
      throw ArgumentError('المدة مش بالسالب');
    }
    final PlatformSettings current = await platformSettings();
    final PlatformSettings next = current.copyWith(
      freeDays: openEnded ? 0 : days,
      freeOpenEnded: openEnded,
    );
    _settingsCache = next;
    await _fees.write(next);
    return _respond<PlatformSettings>(next);
  }

  @override
  Future<PlatformEarnings> platformEarnings() async {
    await _requireOwner('إيراد المنصة لصاحب المنصة بس.');
    int gross = 0;
    int commission = 0;
    int gateway = 0;
    int charges = 0;
    for (final Booking b in _bookings) {
      final MoneySplit? split = b.split;
      if (split == null) {
        continue;
      }
      charges++;
      gross += split.amount;
      commission += split.commission;
      gateway += split.gatewayFee;
    }
    return _respond<PlatformEarnings>(PlatformEarnings(
      charges: charges,
      gross: gross,
      commission: commission,
      gatewayFee: gateway,
    ));
  }

  // ---- Gym ratings -------------------------------------------------------
  //
  // A rating is earned by a period the member actually completed at that gym.
  // The four rules live here, in the data layer, so a screen that forgets to
  // hide the stars still cannot write a rating that breaks them.

  @override
  Future<List<MemberSubscription>> memberSubscriptions(String memberId) async =>
      _respond<List<MemberSubscription>>(
          await _subscriptions.read(memberId));

  @override
  Future<void> cancelPurchase({
    required String gymId,
    required DateTime startedAt,
  }) async {
    await _subscriptions.cancelNewest(_member.id, gymId, DateTime.now());
  }

  GymRatingBlock _ratingBlock(
    List<MemberSubscription> subs,
    List<GymRating> ratings,
    String memberId,
    String gymId,
    DateTime now,
  ) {
    final List<MemberSubscription> mine = <MemberSubscription>[
      for (final MemberSubscription s in subs)
        if (s.gymId == gymId) s,
    ];
    if (mine.isEmpty) {
      return GymRatingBlock.notSubscribed;
    }
    mine.sort((MemberSubscription a, MemberSubscription b) =>
        a.startedAt.compareTo(b.startedAt));
    final MemberSubscription latest = mine.last;
    if (latest.canceled) {
      return GymRatingBlock.canceled;
    }
    if (now.isBefore(latest.endsAt)) {
      return GymRatingBlock.notFinished;
    }
    final bool rated = ratings.any((GymRating r) =>
        r.gymId == gymId && r.memberId == memberId);
    return rated ? GymRatingBlock.alreadyRated : GymRatingBlock.none;
  }

  @override
  Future<GymRatingBlock> gymRatingBlock(String gymId) async {
    final GymRatingBlock block = _ratingBlock(
      await _subscriptions.read(_member.id),
      await _gymRatings.read(),
      _member.id,
      gymId,
      DateTime.now(),
    );
    return _respond<GymRatingBlock>(block);
  }

  @override
  Future<GymRating?> gymRating(String gymId) async {
    final List<GymRating> all = await _gymRatings.read();
    for (final GymRating r in all) {
      if (r.gymId == gymId && r.memberId == _member.id) {
        return _respond<GymRating?>(r);
      }
    }
    return _respond<GymRating?>(null);
  }

  @override
  Future<List<GymRating>> gymRatings(String gymId) async {
    final List<GymRating> all = await _gymRatings.read();
    final List<GymRating> mine = <GymRating>[
      for (final GymRating r in all)
        if (r.gymId == gymId) r,
    ];
    mine.sort((GymRating a, GymRating b) => b.createdAt.compareTo(a.createdAt));
    return _respond<List<GymRating>>(mine);
  }

  // ---- Location and the nearby list ---------------------------------------

  static const String _locationKey = 'gymreach.location.consent.v1';

  @override
  Future<LocationConsent> locationConsent() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_locationKey);
    if (raw == null || raw.isEmpty) {
      return _respond<LocationConsent>(const LocationConsent(granted: false));
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return _respond<LocationConsent>(LocationConsent.fromJson(decoded));
      }
    } on FormatException {
      return _respond<LocationConsent>(const LocationConsent(granted: false));
    }
    return _respond<LocationConsent>(const LocationConsent(granted: false));
  }


  @override
  Future<LocationConsent> setLocationConsent({
    required bool granted,
    required String city,
    required String area,
    double? lat,
    double? lng,
  }) async {
    // Agreeing asks the device for one fix, there and then. If the member
    // refuses the permission, or no fix arrives, the area he typed is what is
    // kept and the nearby list stays unranked: a point is never invented.
    ({double lat, double lng})? fix;
    if (granted) {
      if (lat != null && lng != null) {
        fix = (lat: lat, lng: lng);
      } else {
        fix = await _deviceLocation.currentFix();
      }
    }
    final LocationConsent consent = LocationConsent(
      granted: granted && fix != null,
      city: city,
      area: area,
      lat: fix?.lat,
      lng: fix?.lng,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_locationKey, jsonEncode(consent.toJson()));
    return _respond<LocationConsent>(consent);
  }

  // ---- A provider's own location -----------------------------------------

  @override
  Future<({double lat, double lng})?> setMemberLocationFromDevice() async {
    // One fix, the same rule as the provider's card: ask, read once, and keep
    // the previous location when nothing comes back.
    final LocationConsent consent = await locationConsent();
    final ({double lat, double lng})? fix =
        await _deviceLocation.currentFix();
    if (fix == null) {
      return _respond<({double lat, double lng})?>(null);
    }
    await setLocationConsent(
      granted: true,
      city: consent.city,
      area: consent.area,
      lat: fix.lat,
      lng: fix.lng,
    );
    return _respond<({double lat, double lng})?>(fix);
  }

  static const String _providerLocationKey = 'gymreach.provider.locations.v1';

  Future<Map<String, dynamic>> _readProviderLocations() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_providerLocationKey);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } on FormatException {
      return <String, dynamic>{};
    }
    return <String, dynamic>{};
  }

  @override
  Future<({double lat, double lng})?> providerLocation(
      String providerId) async {
    final Map<String, dynamic> all = await _readProviderLocations();
    final Object? row = all[providerId];
    if (row is Map<String, dynamic> &&
        row['lat'] is num &&
        row['lng'] is num) {
      return (
        lat: (row['lat'] as num).toDouble(),
        lng: (row['lng'] as num).toDouble()
      );
    }
    return _respond<({double lat, double lng})?>(null);
  }

  @override
  Future<({double lat, double lng})?> currentDeviceLocation() async =>
      _respond<({double lat, double lng})?>(await _deviceLocation.currentFix());

  @override
  LocationProblem? get lastLocationProblem => _deviceLocation.lastProblem;

  @override
  Future<({double lat, double lng})?> setProviderLocationFromDevice(
      String providerId) async {
    // The same one-fix rule as the member's consent: ask, read once, and keep
    // what was there before if nothing comes back.
    final ({double lat, double lng})? fix =
        await _deviceLocation.currentFix();
    if (fix == null) {
      return _respond<({double lat, double lng})?>(null);
    }
    await setProviderLocation(
        providerId: providerId, lat: fix.lat, lng: fix.lng);
    return _respond<({double lat, double lng})?>(fix);
  }

  @override
  Future<void> setProviderLocation({
    required String providerId,
    required double lat,
    required double lng,
  }) async {
    final String? email = _activeEmail;
    if (email == null) {
      throw StateError('سجّل دخول الأول.');
    }
    final String? ownProvider = (await providerFor(email))?.providerId;
    // The same provider is known by two ids: the one its dashboard opens with
    // and the managed id the owner's switches live on.
    final bool mine = ownProvider != null &&
        (ownProvider == providerId ||
            _managedIdFor(ownProvider) == providerId ||
            _managedIdFor(providerId) == ownProvider);
    if (!mine && !await _isOwner(email)) {
      throw StateError('المكان بيحدده المقدم نفسه أو صاحب المنصة.');
    }
    if (lat.abs() > 90 || lng.abs() > 180) {
      throw ArgumentError('إحداثيات مش صحيحة');
    }
    final Map<String, dynamic> all = await _readProviderLocations();
    all[providerId] = <String, dynamic>{'lat': lat, 'lng': lng};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_providerLocationKey, jsonEncode(all));
    await _respond<void>(null);
  }

  // ---- The gym's own edits to a branch -----------------------------------

  /// The gym that owns [gymId], or the platform owner. Anyone else is refused:
  /// a member never writes to a branch.
  Future<void> _mayEditBranch(String branchId) async {
    final String? email = _activeEmail;
    if (email == null) {
      throw StateError('سجّل دخول الأول.');
    }
    if (await _isOwner(email)) {
      return;
    }
    final String? own = (await providerFor(email))?.providerId;
    if (own == null) {
      throw StateError('الفروع بيعدّلها الجيم نفسه أو صاحب المنصة.');
    }
    final String? gymId = await _branchGymId(branchId);
    // The same gym is known by two ids: the one its dashboard opens with and
    // the managed id the owner's switches live on.
    final bool mine = gymId != null &&
        (gymId == own ||
            _managedIdFor(own) == gymId ||
            _managedIdFor(gymId) == own);
    if (!mine) {
      throw StateError('الفروع بيعدّلها الجيم نفسه أو صاحب المنصة.');
    }
  }

  /// Which gym a branch belongs to, from the listed branches.
  Future<String?> _branchGymId(String branchId) async {
    for (final MapEntry<String, List<GymBranch>> entry in _branches.entries) {
      for (final GymBranch b in entry.value) {
        if (b.id == branchId) {
          return entry.key;
        }
      }
    }
    return null;
  }

  @override
  Future<void> updateBranch({
    required String branchId,
    String? name,
    String? address,
    String? phone,
  }) async {
    await _mayEditBranch(branchId);
    final Map<String, BranchEdits> all = await _branchEdits.read();
    final BranchEdits current = all[branchId] ?? const BranchEdits();
    all[branchId] = current.copyWith(
      name: (name ?? '').trim().isEmpty ? null : name!.trim(),
      address: (address ?? '').trim().isEmpty ? null : address!.trim(),
      phone: (phone ?? '').trim().isEmpty ? null : phone!.trim(),
    );
    await _branchEdits.write(all);
    await _respond<void>(null);
  }

  @override
  Future<({double lat, double lng})?> setBranchLocationFromDevice(
      String branchId) async {
    await _mayEditBranch(branchId);
    final ({double lat, double lng})? fix =
        await _deviceLocation.currentFix();
    if (fix == null) {
      return _respond<({double lat, double lng})?>(null);
    }
    final Map<String, BranchEdits> all = await _branchEdits.read();
    final BranchEdits current = all[branchId] ?? const BranchEdits();
    all[branchId] = current.copyWith(lat: fix.lat, lng: fix.lng);
    await _branchEdits.write(all);
    return _respond<({double lat, double lng})?>(fix);
  }

  @override
  Future<List<String>> branchEquipment(String branchId) async {
    final Map<String, BranchEdits> all = await _branchEdits.read();
    return _respond<List<String>>(
        all[branchId]?.equipment ?? const <String>[]);
  }

  @override
  Future<void> addBranchEquipment(String branchId, String item) async {
    await _mayEditBranch(branchId);
    final String clean = item.trim();
    if (clean.isEmpty) {
      throw ArgumentError('اكتب اسم الجهاز');
    }
    final Map<String, BranchEdits> all = await _branchEdits.read();
    final BranchEdits current = all[branchId] ?? const BranchEdits();
    if (current.equipment.contains(clean)) {
      return _respond<void>(null);
    }
    all[branchId] = current.copyWith(
        equipment: <String>[...current.equipment, clean]);
    await _branchEdits.write(all);
    await _respond<void>(null);
  }

  @override
  Future<void> removeBranchEquipment(String branchId, String item) async {
    await _mayEditBranch(branchId);
    final Map<String, BranchEdits> all = await _branchEdits.read();
    final BranchEdits current = all[branchId] ?? const BranchEdits();
    all[branchId] = current.copyWith(
        equipment: current.equipment
            .where((String e) => e != item)
            .toList(growable: false));
    await _branchEdits.write(all);
    await _respond<void>(null);
  }

  @override
  Future<NearbyResult> nearby() async {
    final LocationConsent consent = await locationConsent();
    await _loadProviderState();
    final Map<String, dynamic> pins = await _readProviderLocations();
    double? distanceTo(double? lat, double? lng) {
      if (!consent.granted || !consent.hasPosition) {
        return null;
      }
      if (lat == null || lng == null) {
        return null;
      }
      return distanceKmBetween(
        fromLat: consent.lat!,
        fromLng: consent.lng!,
        toLat: lat,
        toLng: lng,
      );
    }
    // The ordinary order: what the app shows when it has no position to rank
    // by. It is the same list, only unranked.
    // A gym is measured from the nearest of its branches that has a pin, so
    // the branch's own location is what the rule runs on.
    final List<NearbyItem> gyms = <NearbyItem>[
      for (final Gym g in _gyms)
        () {
          // The nearest branch that has a pin is the gym's place on the map
          // and the one its distance is measured to: one branch, not an
          // average of several.
          GymBranch? nearest;
          double? best;
          for (final GymBranch b in _branches[g.id] ?? const <GymBranch>[]) {
            if (b.lat == null || b.lng == null) {
              continue;
            }
            final double? d = distanceTo(b.lat, b.lng);
            if (d != null && (best == null || d < best)) {
              best = d;
              nearest = b;
            }
          }
          nearest ??= (_branches[g.id] ?? const <GymBranch>[])
              .where((GymBranch b) => b.lat != null && b.lng != null)
              .firstOrNull;
          return NearbyItem(
            id: g.id,
            name: g.name,
            kind: NearbyKind.gym,
            rating: g.rating,
            // Only a real pin measured from the member's own position. The
            // record's distanceKm is a typed number and is never shown as if
            // it were a measurement.
            distanceKm: best,
            lat: nearest?.lat,
            lng: nearest?.lng,
          );
        }(),
    ];
    // The same ratings the trainers screen shows: a coach's stars come from
    // members' reviews, and this screen used to read the seeded objects, where
    // the rating is 0, so the same coach was 4.7 on one screen and 0.0 here.
    final List<Coach> nearbyCoaches =
        await _withRatings(_coaches.take(6).toList(growable: false));
    final List<NearbyItem> coaches = <NearbyItem>[
      for (final Coach c in nearbyCoaches)
        NearbyItem(
          id: c.id,
          name: c.name,
          kind: NearbyKind.coach,
          rating: c.rating,
          // A coach's own pin, once the coach sets it. Without one there is no
          // distance to rank on, and none is invented.
          distanceKm: () {
            final Object? pin =
                pins[c.id] ?? pins[_managedIdFor(c.id)];
            if (pin is Map<String, dynamic>) {
              return distanceTo(
                pin['lat'] is num ? (pin['lat'] as num).toDouble() : null,
                pin['lng'] is num ? (pin['lng'] as num).toDouble() : null,
              );
            }
            return null;
          }(),
          // The coach's own pin, the same one his distance came from.
          lat: () {
            final Object? pin = pins[c.id] ?? pins[_managedIdFor(c.id)];
            return pin is Map<String, dynamic> && pin['lat'] is num
                ? (pin['lat'] as num).toDouble()
                : null;
          }(),
          lng: () {
            final Object? pin = pins[c.id] ?? pins[_managedIdFor(c.id)];
            return pin is Map<String, dynamic> && pin['lng'] is num
                ? (pin['lng'] as num).toDouble()
                : null;
          }(),
        ),
    ];
    final List<NearbyItem> items = <NearbyItem>[...gyms, ...coaches];
    return _respond<NearbyResult>(NearbyResult(
      items: consent.granted ? NearbyRanking.order(items) : items,
      ranked: consent.granted,
      area: consent.area,
    ));
  }

  // ---- The platform's thread with one gym ---------------------------------
  //
  // Two parties only: the platform owner and that gym. Bodies are stored
  // through [ChatCipher], so the device holds ciphertext rather than the words.
  // This is at-rest encryption on the device, not end-to-end encryption, and
  // not a claim that a third party cannot read it: that needs the server.

  static const String _platformChatKey = 'gymreach.platform.chat.v1';
  static const String _platformChatCipherKey = 'gymreach.platform.chat.key';

  ChatCipher? _cipher;

  Future<ChatCipher> _chatCipher() async {
    if (_cipher != null) {
      return _cipher!;
    }
    final prefs = await SharedPreferences.getInstance();
    String? key = prefs.getString(_platformChatCipherKey);
    if (key == null || key.isEmpty) {
      Random rng;
      try {
        rng = Random.secure();
      } on Object {
        rng = Random(DateTime.now().microsecondsSinceEpoch);
      }
      key = base64Encode(
          List<int>.generate(32, (_) => rng.nextInt(256)));
      await prefs.setString(_platformChatCipherKey, key);
    }
    return _cipher = LocalChatCipher(key);
  }

  /// Who is reading: the platform owner, or one gym's own account.
  Future<String?> _chatGymIdFor(String? email) async {
    if (email == null || email.isEmpty) {
      return null;
    }
    final ProviderInvite? invite = await providerFor(email);
    if (invite != null && invite.kind == ProviderKind.gym) {
      return invite.providerId;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _readChatRows() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_platformChatKey);
    if (raw == null || raw.isEmpty) {
      return <Map<String, dynamic>>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List) {
        return <Map<String, dynamic>>[
          for (final dynamic row in decoded)
            if (row is Map<String, dynamic>) row,
        ];
      }
    } on FormatException {
      return <Map<String, dynamic>>[];
    }
    return <Map<String, dynamic>>[];
  }

  Future<void> _writeChatRows(List<Map<String, dynamic>> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_platformChatKey, jsonEncode(rows));
  }

  Future<void> _assertChatAccess(String gymId) async {
    final String? email = _activeEmail;
    if (email == null) {
      throw StateError('سجّل دخول الأول.');
    }
    if (await _isOwner(email)) {
      return;
    }
    final String? mine = await _chatGymIdFor(email);
    if (mine != gymId) {
      throw StateError('المحادثة دي بين المنصة والجيم بس.');
    }
  }

  @override
  Future<List<PlatformChatMessage>> platformThread(String gymId) async {
    await _assertChatAccess(gymId);
    final ChatCipher cipher = await _chatCipher();
    final List<Map<String, dynamic>> rows = await _readChatRows();
    return _respond<List<PlatformChatMessage>>(<PlatformChatMessage>[
      for (final Map<String, dynamic> r in rows)
        if (r['gymId'] == gymId)
          PlatformChatMessage(
            id: '${r['id']}',
            gymId: gymId,
            side: r['side'] == 'gym' ? ChatSide.gym : ChatSide.owner,
            body: cipher.decrypt('${r['body']}'),
            at: DateTime.tryParse('${r['at']}') ?? DateTime.now(),
          ),
    ]);
  }

  @override
  Future<PlatformChatMessage> sendPlatformMessage({
    required String gymId,
    required String body,
  }) async {
    await _assertChatAccess(gymId);
    if (body.trim().isEmpty) {
      throw ArgumentError('اكتب رسالة');
    }
    final String email = _activeEmail!;
    final bool owner = await _isOwner(email);
    final ChatCipher cipher = await _chatCipher();
    final DateTime now = DateTime.now();
    final PlatformChatMessage message = PlatformChatMessage(
      id: 'PM-${now.microsecondsSinceEpoch}',
      gymId: gymId,
      side: owner ? ChatSide.owner : ChatSide.gym,
      body: body.trim(),
      at: now,
    );
    final List<Map<String, dynamic>> rows = await _readChatRows();
    rows.add(<String, dynamic>{
      'id': message.id,
      'gymId': gymId,
      'side': message.side.name,
      'body': cipher.encrypt(message.body),
      'at': now.toIso8601String(),
    });
    await _writeChatRows(rows);
    // A gym's message raises the owner's notification; the owner's own reply
    // does not need to notify the owner.
    if (!owner) {
      await _notice(
        const NoticeScope(NoticeRole.admin, 'platform'),
        'chat:$gymId:${message.id}',
        'رسالة من جيم',
        message.body,
        now,
      );
    }
    return _respond<PlatformChatMessage>(message);
  }

  // ---- Broadcasts ---------------------------------------------------------
  //
  // One audience per send, by construction: the audience is a single enum
  // value, so a call cannot reach gyms and members at once.

  static const String _broadcastsKey = 'gymreach.broadcasts.v1';

  @override
  Future<Broadcast> sendBroadcast({
    required BroadcastAudience audience,
    required String title,
    required String body,
  }) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('البث لصاحب المنصة بس.');
    }
    if (title.trim().isEmpty || body.trim().isEmpty) {
      throw ArgumentError('اكتب عنوان الرسالة ونصها');
    }
    await _loadProviderState();
    final DateTime now = DateTime.now();
    final String id = 'BC-${now.microsecondsSinceEpoch}';
    final List<NoticeScope> targets = <NoticeScope>[];
    switch (audience) {
      case BroadcastAudience.gyms:
        for (final ManagedProvider p in _managedProviders) {
          if (p.kind == ProviderKind.gym && p.active) {
            targets.add(NoticeScope(NoticeRole.gym, p.id));
          }
        }
      case BroadcastAudience.coaches:
        for (final ManagedProvider p in _managedProviders) {
          if (p.kind == ProviderKind.coach && p.active) {
            targets.add(NoticeScope(NoticeRole.coach, p.id));
          }
        }
      case BroadcastAudience.members:
        targets.add(NoticeScope(NoticeRole.member, _member.id));
    }
    for (final NoticeScope scope in targets) {
      await _notice(scope, 'broadcast:$id', title.trim(), body.trim(), now);
    }
    final Broadcast sent = Broadcast(
      id: id,
      audience: audience,
      title: title.trim(),
      body: body.trim(),
      sentAt: now,
      recipients: targets.length,
    );
    final List<Broadcast> history = await _readBroadcasts();
    history.insert(0, sent);
    await _writeBroadcasts(history);
    return _respond<Broadcast>(sent);
  }

  Future<List<Broadcast>> _readBroadcasts() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_broadcastsKey);
    if (raw == null || raw.isEmpty) {
      return <Broadcast>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List) {
        return <Broadcast>[
          for (final dynamic row in decoded)
            if (row is Map<String, dynamic>)
              Broadcast(
                id: '${row['id']}',
                audience: BroadcastAudience.values.firstWhere(
                  (BroadcastAudience a) => a.name == row['audience'],
                  orElse: () => BroadcastAudience.members,
                ),
                title: '${row['title']}',
                body: '${row['body']}',
                sentAt: DateTime.tryParse('${row['sentAt']}') ?? DateTime.now(),
                recipients: row['recipients'] is int
                    ? row['recipients'] as int
                    : 0,
              ),
        ];
      }
    } on FormatException {
      return <Broadcast>[];
    }
    return <Broadcast>[];
  }

  Future<void> _writeBroadcasts(List<Broadcast> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _broadcastsKey,
        jsonEncode(<Map<String, dynamic>>[
          for (final Broadcast b in rows)
            <String, dynamic>{
              'id': b.id,
              'audience': b.audience.name,
              'title': b.title,
              'body': b.body,
              'sentAt': b.sentAt.toIso8601String(),
              'recipients': b.recipients,
            }
        ]));
  }

  @override
  Future<List<Broadcast>> broadcasts() async =>
      _respond<List<Broadcast>>(await _readBroadcasts());

  // ---- Redemption of gym gold stars --------------------------------------

  static const String _redemptionsKey = 'gymreach.redemptions.v1';

  Future<List<RedemptionRequest>> _readRedemptions() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_redemptionsKey);
    if (raw == null || raw.isEmpty) {
      return <RedemptionRequest>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List) {
        return <RedemptionRequest>[
          for (final dynamic row in decoded)
            if (row is Map<String, dynamic>)
              if (RedemptionRequest.fromJson(row) != null)
                RedemptionRequest.fromJson(row)!,
        ];
      }
    } on FormatException {
      return <RedemptionRequest>[];
    }
    return <RedemptionRequest>[];
  }

  Future<void> _writeRedemptions(List<RedemptionRequest> rows) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _redemptionsKey,
        jsonEncode(<Map<String, dynamic>>[
          for (final RedemptionRequest r in rows) r.toJson()
        ]));
  }

  @override
  Future<RedemptionRequest> requestPremiumRedemption({
    required String gymId,
    required int stars,
  }) async {
    if (stars <= 0) {
      throw ArgumentError('عدد النجوم لازم يكون أكبر من صفر');
    }
    final Gym gym = await this.gym(gymId) ?? _gyms.first;
    final List<RedemptionRequest> rows = await _readRedemptions();
    final RedemptionRequest request = RedemptionRequest(
      id: 'RD-${DateTime.now().microsecondsSinceEpoch}',
      gymId: gym.id,
      gymName: gym.name,
      stars: stars,
      requestedAt: DateTime.now(),
    );
    rows.insert(0, request);
    await _writeRedemptions(rows);
    // The owner hears about it in the admin inbox, and the notice names the
    // gym and the star count so no screen has to be opened to know the ask.
    await _notice(
      const NoticeScope(NoticeRole.admin, 'platform'),
      'redemption:${request.id}',
      'طلب تحويل نجوم: ${gym.name}',
      '${gym.name} طالب تحويل $stars نجمة ذهبية لأيام Premium. حدد الأيام ووافق.',
      request.requestedAt,
    );
    return _respond<RedemptionRequest>(request);
  }

  @override
  Future<List<RedemptionRequest>> redemptionRequests() async {
    final List<RedemptionRequest> rows = await _readRedemptions();
    return _respond<List<RedemptionRequest>>(rows);
  }

  @override
  Future<RedemptionRequest> approveRedemption({
    required String requestId,
    required int premiumDays,
  }) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('أيام Premium بيحددها صاحب المنصة.');
    }
    if (premiumDays <= 0) {
      throw ArgumentError('الأيام لازم تكون أكبر من صفر');
    }
    final List<RedemptionRequest> rows = await _readRedemptions();
    for (int i = 0; i < rows.length; i++) {
      if (rows[i].id != requestId) {
        continue;
      }
      final RedemptionRequest approved = rows[i].approved(premiumDays);
      rows[i] = approved;
      await _writeRedemptions(rows);
      await _notice(
        NoticeScope(NoticeRole.gym, approved.gymId),
        'redemption-ok:${approved.id}',
        'نجومك اتحولت',
        'المنصة وافقت على ${approved.stars} نجمة ذهبية مقابل $premiumDays يوم Premium.',
        DateTime.now(),
      );
      return _respond<RedemptionRequest>(approved);
    }
    throw StateError('الطلب مش موجود.');
  }

  /// The same device store the auth service writes attribution into, so the
  /// gym sees exactly the signups its code produced.
  final ReferralStore _gymShares = ReferralStore();

  @override
  Future<String> gymShareCode(String gymId) async =>
      _respond<String>(await _gymShares.gymCodeFor(gymId));

  @override
  Future<List<GymShareSignup>> gymShareSignups(String gymId) async {
    final List<Map<String, dynamic>> rows = await _gymShares.gymSignups(gymId);
    return _respond<List<GymShareSignup>>(<GymShareSignup>[
      for (final Map<String, dynamic> r in rows)
        GymShareSignup(
          email: '${r['email']}',
          name: '${r['name']}',
          points: r['points'] as int,
          at: DateTime.tryParse('${r['at']}') ?? DateTime.now(),
        ),
    ]);
  }

  @override
  Future<int> rewardGymShareMember({
    required String gymId,
    required String email,
    required int points,
  }) async {
    final String? providerEmail = _activeEmail;
    final bool providerOwns =
        providerEmail != null && await providerFor(providerEmail) != null;
    if (!providerOwns && !await _isOwner(providerEmail)) {
      throw StateError('النقاط بيديها الجيم اللي الكود بتاعه.');
    }
    if (points <= 0) {
      throw ArgumentError('النقاط لازم تكون أكبر من صفر');
    }
    return _respond<int>(await _gymShares.rewardGymSignup(gymId, email, points));
  }

  @override
  Future<List<GymPointsEntry>> memberGymPointEntries() async {
    final String email = _activeEmail ?? '';
    final List<Map<String, dynamic>> rows =
        await _gymShares.gymPointEntries(email);
    return _respond<List<GymPointsEntry>>(<GymPointsEntry>[
      for (final Map<String, dynamic> r in rows)
        GymPointsEntry(
          gymId: '${r['gymId']}',
          gymName: _gyms
              .firstWhere((Gym g) => g.id == r['gymId'],
                  orElse: () => _gyms.first)
              .name,
          points: r['points'] as int,
          at: DateTime.tryParse('${r['at']}') ?? DateTime.now(),
        ),
    ]);
  }

  @override
  Future<int> memberGymPoints(String email) async =>
      _respond<int>(await _gymShares.gymPointsFor(email));

  @override
  Future<List<GymRating>> allGymRatings() async {
    final List<GymRating> all = await _gymRatings.read();
    all.sort((GymRating a, GymRating b) => b.createdAt.compareTo(a.createdAt));
    return _respond<List<GymRating>>(all);
  }

  @override
  Future<void> removeGymRating(String ratingId) async {
    final String? email = _activeEmail;
    if (!await _isOwner(email)) {
      throw StateError('شيل التقييم من صاحب المنصة بس.');
    }
    await _gymRatings.remove(ratingId);
    await _respond<void>(null);
  }

  @override
  Future<GymRating> rateGym({
    required String gymId,
    required int stars,
    String note = '',
  }) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError('التقييم من نجمة لخمس');
    }
    final GymRatingBlock block = _ratingBlock(
      await _subscriptions.read(_member.id),
      await _gymRatings.read(),
      _member.id,
      gymId,
      DateTime.now(),
    );
    if (block != GymRatingBlock.none) {
      throw StateError(block.message);
    }
    final GymRating rating = GymRating(
      id: 'RT-${DateTime.now().microsecondsSinceEpoch}',
      gymId: gymId,
      memberId: _member.id,
      memberName: _member.name,
      stars: stars,
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    await _gymRatings.add(rating);
    return _respond<GymRating>(rating);
  }

  @override
  Future<GymRating> replyToGymRating({
    required String ratingId,
    required String reply,
  }) async {
    final List<GymRating> rows = await _gymRatings.read();
    final int at = rows.indexWhere((GymRating r) => r.id == ratingId);
    if (at < 0) {
      throw StateError('مفيش تقييم بالرقم ده.');
    }
    final GymRating answered =
        rows[at].withReply(reply.trim(), DateTime.now());
    final List<GymRating> next = List<GymRating>.of(rows)..[at] = answered;
    await _gymRatings.write(next);
    return _respond<GymRating>(answered);
  }

  @override
  Future<Uint8List?> profilePhoto() async {
    return _photos.read();
  }

  @override
  Future<void> setProfilePhoto(Uint8List? bytes) async {
    if (bytes == null) {
      await _photos.clear();
      return;
    }
    await _photos.write(bytes);
  }

  // -------------------------------------------------------------------
  // Training (mock)
  // -------------------------------------------------------------------

  @override
  Future<List<WorkoutResult>> workoutHistory(String memberId) async {
    if (memberId != _member.id) return <WorkoutResult>[];
    final prefs = await SharedPreferences.getInstance();
    final rows =
        (jsonDecode(prefs.getString('gymreach.workouts.$memberId') ?? '[]')
            as List<dynamic>);
    return rows
        .map((row) => WorkoutResult.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> saveWorkoutResult(String memberId, WorkoutResult result) async {
    if (memberId != _member.id) throw StateError('الحساب اتغير.');
    final rows = await workoutHistory(memberId);
    if (rows.any((r) => r.id == result.id)) return;
    final prefs = await SharedPreferences.getInstance();
    if (memberId != _member.id) throw StateError('الحساب اتغير.');
    if (!await prefs.setString('gymreach.workouts.$memberId',
        jsonEncode(<WorkoutResult>[result, ...rows]))) {
      throw StateError('مقدرناش نحفظ التمرين.');
    }
  }

  Workout _today = const Workout(
    id: 'full-body',
    title: 'تمرين الجسم كامل',
    categoryId: 'strength',
    level: 'متوسط',
    minutes: 45,
    kcal: 520,
    exercises: <Exercise>[
      Exercise(
          id: 'pushups',
          name: 'ضغط أرضي',
          sets: 3,
          reps: 15,
          restSeconds: 20,
          durationSeconds: 30,
          libraryId: 'Push-Up'),
      Exercise(
          id: 'squats',
          name: 'سكوات بوزن الجسم',
          sets: 3,
          reps: 20,
          restSeconds: 20,
          durationSeconds: 40,
          libraryId: 'Barbell Full Squat'),
      Exercise(
          id: 'plank',
          name: 'بلانك',
          sets: 3,
          reps: 45,
          restSeconds: 25,
          durationSeconds: 45,
          libraryId: 'Plank'),
      Exercise(
          id: 'rows',
          name: 'سحب كيبل قاعد',
          sets: 3,
          reps: 12,
          restSeconds: 25,
          durationSeconds: 35,
          libraryId: 'Seated Cable Row'),
      Exercise(
          id: 'lunges',
          name: 'لانجز بالدمبل',
          sets: 3,
          reps: 12,
          restSeconds: 0,
          durationSeconds: 40,
          libraryId: 'Dumbbell Lunges Walking'),
    ],
  );

  /// A timed circuit for each muscle group, so "بالوقت" is not only the full
  /// body session. Every exercise is a work interval with a short rest.
  static Workout _timed(
    String id,
    String title,
    List<(String, String, String)> rows,
  ) =>
      Workout(
        id: id,
        title: title,
        categoryId: 'strength',
        level: 'متوسط',
        // 2 sets x (40s work + 20s rest) per exercise, in minutes.
        minutes: rows.length * 2,
        kcal: rows.length * 60,
        exercises: <Exercise>[
          for (final (String key, String name, String library) in rows)
            Exercise(
              id: key,
              name: name,
              sets: 2,
              reps: 0,
              restSeconds: 20,
              durationSeconds: 40,
              libraryId: library,
            ),
        ],
      );

  late final Map<String, Workout> _workouts = <String, Workout>{
    'full-body': _today,
    'timed-chest': _timed('timed-chest', 'تمرين الصدر بالوقت', <(String, String, String)>[
      ('bench', 'بنش برس بالبار', 'Bench Press'),
      ('dbpress', 'بنش برس بالدمبل', 'Benchpress Dumbbells'),
      ('cable', 'كروس أوفر بالكابل', 'Cable Cross-over'),
      ('fly', 'رفرفة صدر على الجهاز', 'Butterfly'),
    ]),
    'timed-back': _timed('timed-back', 'تمرين الظهر بالوقت', <(String, String, String)>[
      ('row', 'تجديف منحني بالبار', 'Bent Over Rowing'),
      ('tbar', 'تجديف بار T', 'Rowing, T-bar'),
      ('pullup', 'عقلة', 'Chin Up'),
      ('rack', 'رفعة ميتة من الراك', 'Rack Deadlift'),
    ]),
    'timed-shoulders': _timed('timed-shoulders', 'تمرين الكتف بالوقت', <(String, String, String)>[
      ('press', 'ضغط كتف بالبار', 'Shoulder Press, Barbell'),
      ('dbpress', 'ضغط كتف بالدمبل', 'Shoulder Press, Dumbbells'),
      ('lateral', 'رفع جانبي بالدمبل', 'Lateral Raises'),
      ('shrug', 'رفع أكتاف بالبار', 'Shrugs, Barbells'),
    ]),
    'timed-arms': _timed('timed-arms', 'تمرين الذراع بالوقت', <(String, String, String)>[
      ('curl', 'بايسبس بالدمبل', 'Biceps Curls With Dumbbell'),
      ('hammer', 'بايسبس مطرقة', 'Hammer Curls'),
      ('skull', 'ترايسبس خلف الراس بالبار المتعرج', 'Skullcrusher SZ-bar'),
      ('dip', 'غطس بين بنكين', 'Dips Between Two Benches'),
    ]),
    'timed-abs': _timed('timed-abs', 'تمرين البطن بالوقت', <(String, String, String)>[
      ('crunch', 'كرانش على بنك مايل', 'Incline Crunches'),
      ('legraise', 'رفع الرجل وانت نايم', 'Leg Raises, Lying'),
      ('side', 'كرانش جانبي', 'Side Crunch'),
    ]),
    'timed-legs': _timed('timed-legs', 'تمرين الرجل بالوقت', <(String, String, String)>[
      ('front', 'سكوات أمامي بالبار', 'Front Squats'),
      ('legpress', 'ليج برس', 'Leg Press on Hackenschmidt Machine'),
      ('lunge', 'لانج بالدمبل ماشي', 'Dumbbell Lunges Walking'),
      ('morning', 'تقويس الظهر بالبار', 'Good Morning'),
    ]),
  };

  @override
  Future<TrainingFeed> trainingFeed() async {
    final history = await workoutHistory(_member.id);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = today.subtract(Duration(days: today.weekday % 7));
    return _respond(
      TrainingFeed(
        categories: const <WorkoutCategory>[
          WorkoutCategory(
              id: 'strength', name: 'حديد', sessions: 12, minutes: 45),
          WorkoutCategory(
              id: 'cardio', name: 'كارديو', sessions: 8, minutes: 30),
          WorkoutCategory(id: 'hiit', name: 'هيت', sessions: 6, minutes: 25),
          WorkoutCategory(
              id: 'mobility', name: 'موبيلتي', sessions: 4, minutes: 20),
        ],
        today: _today,
        timedWorkouts: _workouts.entries
            .where((MapEntry<String, Workout> e) => e.key != 'full-body')
            .map((MapEntry<String, Workout> e) => e.value)
            .toList(growable: false),
        streakDays: visitStreak(_visits.map((Visit v) => v.startedAt)),
        weekDone: history
            .where(
                (r) => r.counts && !r.at.isBefore(week) && !r.at.isAfter(now))
            .length,
        weekTarget: 5,
      ),
    );
  }

  @override
  Future<Workout> workout(String workoutId) async =>
      _respond(_workouts[workoutId] ?? _today);

  @override
  Future<Workout> logSet({
    required String workoutId,
    required String exerciseId,
  }) async {
    _today = _today.copyWith(
      exercises: _today.exercises.map((Exercise e) {
        if (e.id != exerciseId || e.isDone) {
          return e;
        }
        return e.copyWith(doneSets: e.doneSets + 1);
      }).toList(growable: false),
    );
    return _respond(_today);
  }

  // -------------------------------------------------------------------
  // Nutrition (mock)
  // -------------------------------------------------------------------

  /// What the member and the nutritionist wrote, on the device. Loaded once,
  /// written on every change: the app remembers what he typed after it closes.
  final NutritionStore _nutritionStore = NutritionStore();
  bool _nutritionLoaded = false;

  /// Reads the device's nutrition records over the seeded ones. A record that
  /// was never written leaves the sample in place, so a first launch looks the
  /// same as it always did and a second launch looks like what he did.
  Future<void> _ensureNutrition() async {
    if (_nutritionLoaded) {
      return;
    }
    _nutritionLoaded = true;
    final List<FoodLogEntry>? entries = await _nutritionStore.readEntries();
    if (entries != null) {
      _log
        ..clear()
        ..addAll(entries);
    }
    final Map<String, bool> done = await _nutritionStore.readMealsDone();
    if (done.isNotEmpty) {
      _day = _day.copyWith(
        meals: _day.meals
            .map((MealEntry m) =>
                done.containsKey(m.id) ? m.copyWith(done: done[m.id]!) : m)
            .toList(growable: false),
      );
    }
    final List<MeasurementWeek>? weeks = await _nutritionStore.readWeeks();
    if (weeks != null && weeks.isNotEmpty) {
      _weeks
        ..clear()
        ..addAll(weeks);
    }
    final Map<String, bool> flags = await _nutritionStore.readFlags();
    if (flags.isNotEmpty) {
      for (final MemberSheet m in _memberSheets) {
        if (flags.containsKey(m.id)) {
          m.reminded = flags[m.id]!;
        }
      }
    }
    final String? goal = await _nutritionStore.readGoal();
    if (goal != null) {
      for (final GoalType type in GoalType.values) {
        if (type.name == goal) {
          _day = _day.copyWith(
            goal: CalorieGoal(maintenance: _day.goal.maintenance, type: type),
          );
        }
      }
    }
  }

  Future<void> _saveEntries() => _nutritionStore.writeEntries(_log);

  Future<void> _saveMealsDone() => _nutritionStore.writeMealsDone(
        <String, bool>{for (final MealEntry m in _day.meals) m.id: m.done},
      );

  late NutritionDay _day = NutritionDay(
    goal: CalorieGoal(maintenance: 2200, type: GoalType.cut),
    // The nutritionist's plan is what he eats against; his own goal is only
    // the fallback when no plan is running.
    planTargetKcal: _sheetFor('me').targetKcal,
    planOwner: 'هبة',
    // Breakfast starts logged, so the totals start where its meal puts them.
    kcalEaten: 420,
    protein: 18,
    carbs: 62,
    fat: 9,
    meals: <MealEntry>[
      MealEntry(
        id: 'm1',
        name: 'شوفان باللبن والموز',
        slot: 'فطار',
        kcal: 420,
        protein: 18,
        carbs: 62,
        fat: 9,
        done: true,
        items: const <PlanItem>[
          PlanItem(name: 'شوفان', grams: 60),
          PlanItem(name: 'لبن', grams: 200),
          PlanItem(name: 'موز', grams: 120),
        ],
      ),
      MealEntry(
        id: 'm2',
        name: 'فراخ مشوي مع رز',
        slot: 'غدا',
        kcal: 680,
        protein: 48,
        carbs: 74,
        fat: 14,
      ),
      MealEntry(
        id: 'm3',
        name: 'تونة وسلطة',
        slot: 'عشا',
        kcal: 380,
        protein: 34,
        carbs: 16,
        fat: 18,
      ),
      MealEntry(
        id: 'm4',
        name: 'زبادي باللوز',
        slot: 'سناك',
        kcal: 220,
        protein: 12,
        carbs: 18,
        fat: 11,
      ),
    ],
  );

  @override
  Future<NutritionDay> nutritionDay() async => _respond(_day);

  @override
  Future<NutritionDay> setNutritionGoal(GoalType type) async {
    await _ensureNutrition();
    _day = _day.copyWith(
      goal: CalorieGoal(maintenance: _day.goal.maintenance, type: type),
    );
    await _nutritionStore.writeGoal(type.name);
    return _respond<NutritionDay>(_day);
  }

  @override
  Future<NutritionDay> setMealDone({
    required String mealId,
    required bool done,
  }) async {
    await _ensureNutrition();
    _day = _day.copyWith(
      meals: _day.meals
          .map((MealEntry m) => m.id == mealId ? m.copyWith(done: done) : m)
          .toList(growable: false),
    );
    await _saveMealsDone();
    return _respond(_day);
  }

  static const List<String> _logDays = <String>[
    'السبت',
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
  ];

  static final List<FoodLogEntry> _log = <FoodLogEntry>[
    FoodLogEntry(
      id: 'fl-1',
      day: 'السبت',
      meal: 'فطار',
      what: 'بيض مسلوق وجبنة قريش وعيش بلدي',
      portion: '2 بيضة + 100 جرام قريش',
      kcal: 420,
    ),
    FoodLogEntry(
      id: 'fl-2',
      day: 'السبت',
      meal: 'غدا',
      what: 'فراخ مشوية ورز وسلطة',
      portion: 'طبق متوسط',
      note: 'الرز كان أكتر من الخطة بشوية',
      kcal: 620,
    ),
    FoodLogEntry(
      id: 'fl-3',
      day: 'الأحد',
      meal: 'فطار',
      what: 'شوفان باللبن وموزة',
      portion: 'كوباية كبيرة',
      kcal: 400,
    ),
  ];

  @override
  Future<FoodLog> foodLog() async {
    await _ensureNutrition();
    return _respond<FoodLog>(
        FoodLog(
          weekLabel: 'الأسبوع 3',
          days: _logDays,
          entries: List<FoodLogEntry>.of(_log),
          targetKcal: _sheetFor('me').targetKcal,
        ),
      );
  }

  @override
  Future<FoodLog> addFoodLogEntry({
    required String day,
    required String meal,
    required String what,
    required String portion,
    required String note,
    required int kcal,
  }) async {
    await _ensureNutrition();
    _log.add(
      FoodLogEntry(
        id: 'fl-${_log.length + 1}',
        day: day,
        meal: meal,
        what: what,
        portion: portion,
        note: note,
        kcal: kcal,
      ),
    );
    await _saveEntries();
    return foodLog();
  }

  Future<List<MemberSheet>> memberSheets() async {
    return _respond<List<MemberSheet>>(List<MemberSheet>.of(_memberSheets));
  }

  @override
  Future<void> remindMeasurements(String memberId) async {
    await _ensureNutrition();
    for (final MemberSheet m in _memberSheets) {
      if (m.id == memberId) {
        m.reminded = true;
      }
    }
    await _nutritionStore.writeFlags(<String, bool>{
      for (final MemberSheet m in _memberSheets) m.id: m.reminded,
    });
  }

  static final List<MemberSheet> _memberSheets = <MemberSheet>[
    MemberSheet(
      id: 'm-1',
      name: 'كريم فؤاد',
      goal: 'تضخيم',
      targetKcal: 2400,
      submittedThisWeek: false,
      weeks: <MeasurementWeek>[
        MeasurementWeek(
          label: 'الأسبوع 1',
          date: '26 نوفمبر',
          values: const <MeasurePoint, double>{
            MeasurePoint.weight: 70.6,
            MeasurePoint.waist: 81,
          },
        ),
        MeasurementWeek(
          label: 'الأسبوع 2',
          date: '3 ديسمبر',
          values: const <MeasurePoint, double>{
            MeasurePoint.weight: 71.4,
            MeasurePoint.waist: 80,
          },
        ),
      ],
    ),
    MemberSheet(
      id: 'm-3',
      name: 'محمد سامح',
      goal: 'تنشيف',
      targetKcal: 1900,
      submittedThisWeek: false,
      weeks: <MeasurementWeek>[
        MeasurementWeek(
          label: 'الأسبوع 1',
          date: '26 نوفمبر',
          values: const <MeasurePoint, double>{
            MeasurePoint.weight: 84.5,
            MeasurePoint.waist: 92,
          },
        ),
        MeasurementWeek(
          label: 'الأسبوع 2',
          date: '3 ديسمبر',
          values: const <MeasurePoint, double>{
            MeasurePoint.weight: 83.2,
            MeasurePoint.waist: 90,
          },
        ),
      ],
    ),
    MemberSheet(
      id: 'm-5',
      name: 'مي عبد الله',
      goal: 'تنشيف',
      targetKcal: 1700,
      submittedThisWeek: true,
      weeks: <MeasurementWeek>[
        MeasurementWeek(
          label: 'الأسبوع 3',
          date: '10 ديسمبر',
          values: const <MeasurePoint, double>{
            MeasurePoint.weight: 68.4,
            MeasurePoint.waist: 77,
          },
        ),
      ],
    ),
    MemberSheet(
      id: 'm-6',
      name: 'ندى سمير',
      goal: 'تنشيف',
      targetKcal: 1600,
      submittedThisWeek: true,
      weeks: <MeasurementWeek>[
        MeasurementWeek(
          label: 'الأسبوع 3',
          date: '10 ديسمبر',
          values: const <MeasurePoint, double>{
            MeasurePoint.weight: 64.8,
            MeasurePoint.waist: 72,
          },
        ),
      ],
    ),
  ];

  Future<MeasurementSheet> measurements() async {
    await _ensureNutrition();
    return _respond<MeasurementSheet>(_sheet());
  }

  @override
  Future<MeasurementSheet> saveMeasurements(
      Map<MeasurePoint, double> values) async {
    await _ensureNutrition();
    _weeks.add(
      MeasurementWeek(
        label: 'الأسبوع ${_weeks.length + 1}',
        date: '10 ديسمبر',
        values: values,
      ),
    );
    await _nutritionStore.writeWeeks(_weeks);
    return _respond<MeasurementSheet>(_sheet());
  }

  MeasurementSheet _sheet() => MeasurementSheet(
        memberName: 'طارق سليم',
        sex: 'male',
        heightCm: 178,
        weeks: List<MeasurementWeek>.of(_weeks),
      );

  static final List<MeasurementWeek> _weeks = <MeasurementWeek>[
    MeasurementWeek(
      label: 'الأسبوع 1',
      date: '26 نوفمبر',
      values: const <MeasurePoint, double>{
        MeasurePoint.weight: 84.5,
        MeasurePoint.chest: 102,
        MeasurePoint.waist: 92,
        MeasurePoint.hips: 100,
        MeasurePoint.arm: 34,
        MeasurePoint.thigh: 58,
      },
    ),
    MeasurementWeek(
      label: 'الأسبوع 2',
      date: '3 ديسمبر',
      values: const <MeasurePoint, double>{
        MeasurePoint.weight: 83.2,
        MeasurePoint.chest: 101,
        MeasurePoint.waist: 90,
        MeasurePoint.hips: 99,
        MeasurePoint.arm: 34,
        MeasurePoint.thigh: 57,
      },
    ),
  ];

  /// One plan per member, seeded on first read. The target is the member's own
  /// and every day's meals add up to it exactly, so the day total on the screen
  /// and the plan target are the same number.
  static final Map<String, WeeklyPlan> _weeklyPlans = <String, WeeklyPlan>{};

  /// "me" is the signed-in member; anything else is a member id from the
  /// nutritionist's list.
  MemberSheet _sheetFor(String memberId) {
    if (memberId == 'me') {
      for (final MemberSheet s in _memberSheets) {
        if (s.name == 'محمد سامح') {
          return s;
        }
      }
      return _memberSheets.first;
    }
    for (final MemberSheet s in _memberSheets) {
      if (s.id == memberId) {
        return s;
      }
    }
    return _memberSheets.first;
  }

  @override
  Future<WeeklyPlan> weeklyPlan(String memberId) async {
    final MemberSheet sheet = _sheetFor(memberId);
    return _respond(_weeklyPlans[sheet.id] ??= _seedPlan(sheet));
  }

  @override
  Future<WeeklyPlan> saveWeeklyPlan(WeeklyPlan plan) async {
    _weeklyPlans[plan.memberId] = WeeklyPlan(
      id: plan.id,
      memberId: plan.memberId,
      nutritionist: plan.nutritionist,
      updated: 'النهاردة',
      targetKcal: plan.targetKcal,
      days: plan.days,
    );
    return _respond(_weeklyPlans[plan.memberId]!);
  }

  /// The meals the demo plan writes in grams.
  ///
  /// Only the ones a nutritionist would weigh out: the rest stay as names,
  /// which is a valid plan and not a meal with its numbers missing.
  static const Map<String, List<PlanItem>> _seedPlanItems =
      <String, List<PlanItem>>{
    'بيض مسلوق + جبنة قريش + عيش بلدي': <PlanItem>[
      PlanItem(name: 'بيض مسلوق', grams: 100),
      PlanItem(name: 'جبنة قريش', grams: 150),
      PlanItem(name: 'عيش بلدي', grams: 60),
    ],
    'صدور فراخ مشوية + رز + سلطة': <PlanItem>[
      PlanItem(name: 'صدور فراخ', grams: 180),
      PlanItem(name: 'رز مسلوق', grams: 150),
      PlanItem(name: 'سلطة خضرا', grams: 120),
    ],
    'شوفان باللبن + موزة': <PlanItem>[
      PlanItem(name: 'شوفان', grams: 60),
      PlanItem(name: 'لبن', grams: 200),
      PlanItem(name: 'موزة', grams: 120),
    ],
    'تونة + خيار وطماطم': <PlanItem>[
      PlanItem(name: 'تونة', grams: 120),
      PlanItem(name: 'خيار', grams: 100),
      PlanItem(name: 'طماطم', grams: 100),
    ],
    'سمك مشوي + رز + خضار سوتيه': <PlanItem>[
      PlanItem(name: 'سمك', grams: 180),
      PlanItem(name: 'رز مسلوق', grams: 140),
      PlanItem(name: 'خضار سوتيه', grams: 150),
    ],
    'زبادي + عسل صغير': <PlanItem>[
      PlanItem(name: 'زبادي', grams: 170),
      PlanItem(name: 'عسل', grams: 15),
    ],
  };

  WeeklyPlan _seedPlan(MemberSheet sheet) {
    final int target = sheet.targetKcal;

    /// The meals of one day, scaled to the member's target. The last meal takes
    /// the remainder so rounding never leaves the day short of the target.
    List<PlanMeal> day(List<List<String?>> rows) {
      const List<double> four = <double>[0.22, 0.33, 0.09, 0.36];
      const List<double> three = <double>[0.30, 0.42, 0.28];
      final List<double> weights = rows.length == 4 ? four : three;
      final List<PlanMeal> meals = <PlanMeal>[];
      int used = 0;
      for (int i = 0; i < rows.length; i++) {
        final bool last = i == rows.length - 1;
        final int kcal = last ? target - used : (target * weights[i]).round();
        used += kcal;
        meals.add(PlanMeal(
          slot: rows[i][0]!,
          name: rows[i][1]!,
          kcal: kcal,
          note: rows[i][2],
          items: _seedPlanItems[rows[i][1]!] ?? const <PlanItem>[],
        ));
      }
      return meals;
    }

    PlanDay planDay(String label, List<List<String?>> rows) =>
        PlanDay(label: label, meals: day(rows));

    return WeeklyPlan(
      id: 'plan-${sheet.id}',
      memberId: sheet.id,
      nutritionist: 'هبة',
      updated: '8 ديسمبر',
      targetKcal: target,
      days: <PlanDay>[
        planDay('السبت', <List<String?>>[
          <String?>[
            'فطار',
            'بيض مسلوق + جبنة قريش + عيش بلدي',
            'لو مش لاقي قريش، زبادي يوناني نفس الحسبة'
          ],
          <String?>['غدا', 'صدور فراخ مشوية + رز + سلطة', null],
          <String?>['سناك', 'مكسرات نيئة 30 جرام', null],
          <String?>['عشا', 'تونة + خيار وطماطم', null],
        ]),
        planDay('الأحد', <List<String?>>[
          <String?>['فطار', 'شوفان باللبن + موزة', null],
          <String?>['غدا', 'لحمة مسلوقة + بطاطس في الفرن', null],
          <String?>['سناك', 'تفاحة + قهوة سادة', null],
          <String?>['عشا', 'بيض أومليت + سلطة خضرا', null],
        ]),
        planDay('الاثنين', <List<String?>>[
          <String?>['فطار', 'فول بزيت زيتون + عيش سن', null],
          <String?>['غدا', 'سمك مشوي + رز + خضار سوتيه', null],
          <String?>['عشا', 'زبادي + عسل صغير', null],
        ]),
        planDay('الثلاثاء', <List<String?>>[
          <String?>['فطار', 'عيش بلدي + جبنة بيضا + طماطم', null],
          <String?>['غدا', 'كفتة مشوية + رز + سلطة', null],
          <String?>['سناك', 'شيك بروتين', null],
          <String?>['عشا', 'شوربة عدس', null],
        ]),
        planDay('الأربعاء', <List<String?>>[
          <String?>['فطار', 'بيض + أفوكادو + توست', null],
          <String?>['غدا', 'فراخ بالليمون + بطاطا مشوية', null],
          <String?>['عشا', 'جبنة قريش + خيار', null],
        ]),
        planDay('الخميس', <List<String?>>[
          <String?>['فطار', 'شوفان + لبن + مكسرات', null],
          <String?>['غدا', 'مندي فراخ من غير جلد + رز', null],
          <String?>['عشا', 'بيض مسلوق + سلطة', null],
        ]),
        planDay('الجمعة', <List<String?>>[
          <String?>[
            'فطار',
            'فطار حر في حدود 500 سعر',
            'يوم الراحة، اختار اللي بتحبه وقف عند الحد'
          ],
          <String?>['غدا', 'بطيخ أو فاكهة الموسم', null],
          <String?>['عشا', 'تونة + عيش سن + سلطة', null],
        ]),
      ],
    );
  }

  Future<List<MealPlan>> mealPlans() async {
    return _respond(const <MealPlan>[
      MealPlan(
        id: 'cut-1700',
        name: 'تنشيف 1700',
        kcal: 1700,
        days: 7,
        note: '3 وجبات + سناك، على هدفك الحالي',
        price: 780,
      ),
      MealPlan(
        id: 'lean',
        name: 'تنشيف 2000',
        kcal: 2000,
        days: 7,
        note: '3 وجبات + سناك، بروتين عالي',
        price: 850,
      ),
      MealPlan(
        id: 'build',
        name: 'تضخيم 2800',
        kcal: 2800,
        days: 7,
        note: '4 وجبات، كارب أعلى',
        price: 1100,
      ),
      MealPlan(
        id: 'coach',
        name: 'مع كوتش',
        kcal: 2400,
        days: 28,
        note: 'خطة متغيرة كل أسبوع + متابعة',
        price: 3200,
        premium: true,
      ),
    ]);
  }
}

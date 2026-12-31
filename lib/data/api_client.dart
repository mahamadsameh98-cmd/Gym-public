import 'dart:typed_data';

import 'location/device_location.dart';

import '../models/expiring_member.dart';
import '../models/gym_offer.dart';
import '../models/visit.dart';
import '../models/admin_dashboard.dart';
import '../models/provider_billing.dart';
import '../models/ad.dart';
import '../models/app_notice.dart';
import '../models/booking.dart';
import '../models/broadcast.dart';
import '../models/branch_hours.dart';
import '../models/chat.dart';
import '../models/community_group.dart';
import 'community/community_source.dart';
import 'entitlements/entitlements.dart';
import 'inbody/inbody_share_store.dart';
import 'member_goal_store.dart';
import 'provider_text_store.dart';
import '../models/gym.dart';
import '../models/gym_analytics.dart';
import '../models/gym_gallery.dart';
import '../models/inbody.dart';
import '../models/gym_entry.dart';
import '../models/gym_rating.dart';
import '../models/gym_dash_tab.dart';
import '../models/gym_share.dart';
import '../models/member.dart';
import '../models/member_subscription.dart';
import '../models/membership.dart';
import '../models/coach.dart';
import '../models/coach_post.dart';
import '../models/coach_session.dart';
import '../models/dashboard.dart';
import '../models/nearby.dart';
import '../models/nutrition.dart';
import '../models/food_log.dart';
import '../models/measurements.dart';
import '../models/nutrition_plan.dart';
import '../models/nutrition_follow_up.dart';
import '../models/plan.dart';
import '../models/money.dart';
import '../models/platform_chat.dart';
import '../models/platform_settings.dart';
import '../models/subscription_plan.dart';
import '../models/platform_hit.dart';
import '../models/redemption_request.dart';
import '../models/provider_dashboard.dart';
import '../models/training.dart';

/// The one data layer of the app.
///
/// Every screen talks to this interface and nothing else. Today the only
/// implementation is [MockApiClient]; when a real backend exists, write a new
/// class that implements [ApiClient] and change the single construction site in
/// `app.dart`. No screen changes.
/// A change the member asked for that the app refused, in his own words.
class ProfileFailure implements Exception {
  const ProfileFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class ApiClient {
  /// True while this client answers from the seeded demo record. Screens that
  /// show it must say so; a live client returns false and the label goes away
  /// on its own, so nobody has to remember to take it off.
  bool get isDemoData => false;

  Stream<String> get noticeChanges;

  Future<List<AppNotice>> notices(NoticeScope scope);

  Future<void> markNoticeRead(NoticeScope scope, String id);

  /// Everything the customer home screen needs, in one round trip.
  Future<HomeFeed> homeFeed({GymQuery query = const GymQuery()});

  /// Gyms near the member, filtered by [query].
  Future<List<Gym>> gyms({GymQuery query = const GymQuery()});

  /// One gym, or null when the id is unknown.
  Future<Gym?> gym(String gymId);

  /// Plans sold by one gym.
  Future<List<Plan>> plans(String gymId);

  /// The signed-in member.
  Future<Member> currentMember();

  void clearActiveAccount();
  Future<GroupAuthority?> communityAuthority();
  Future<List<CommunityGroup>> communityGroups({String search = ''});

  /// The same list, with the answer to "is this the device's last copy?".
  Future<CommunityList> communityGroupsWithState({String search = ''});
  Future<String?> communityCreationScope();
  Future<bool> canCreateCommunityGroup();
  Future<void> grantCommunityCreation(String providerId, String? scopeId);
  Future<String> createCommunityGroup(
      String name, String icon, CommunityScope scope, String scopeId);
  Future<void> editCommunityGroup(String id, String name, String icon);
  Future<void> suspendCommunityGroup(String id, bool suspend);
  Future<void> requestCommunityJoin(String id);
  Future<List<GroupApplicant>> communityApplicants(String id);
  Future<void> decideCommunityJoin(String id, String memberId, bool approve);
  Future<void> setCommunityModerator(String id, String? memberId);

  /// The sponsored ads running right now, newest first. A gym's own ads come
  /// from here too, filtered by [gymId].
  Future<List<SponsoredAd>> ads({String? gymId});

  /// Every ad the platform has, running or not, for the admin's list. A gym
  /// sees its own through [ads] with [gymId] set.
  Future<List<SponsoredAd>> allAds();

  /// A gym writes an ad. It is inactive until the platform activates it.
  Future<SponsoredAd> createAd({
    required String gymId,
    required String headline,
    required String offer,
    required AdTarget target,
    required String targetRef,
    String imageUrl = '',
  });

  /// The platform switches an ad on for [days] from today, thirty by default.
  Future<SponsoredAd> activateAd({required String adId, int days = 30});

  /// The platform ends an ad before its period runs out. The record stays, so
  /// the history of what ran is not lost.
  Future<SponsoredAd> endAd(String adId);

  /// Points the data layer at the account that just signed in, so every read
  /// below is that account's own record. A real client would take the token
  /// from here instead of a member key.
  /// [name] is the name the member signed up with, so a new record starts with
  /// the person's own name rather than the part of his email before the @.
  /// Tells the data layer that the signed-in account carries the platform's
  /// super-admin role. It is an addition to the device owner record, never a
  /// replacement: either one opens the platform's screens.
  /// Tells the data layer what the session says about this account's platform
  /// role.
  ///
  /// The session's answer comes from `owners/{uid}` in the database, read at
  /// sign-in. That is enough while the data is local, and it is the seam for
  /// when it is not: the real client must re-read `owners/{uid}` on every admin
  /// call and must not trust this flag, because a client that asserts its own
  /// admin-ness is a client that can be told to lie.
  void setSuperAdmin(bool value);

  Future<void> setActiveAccount(
    String email, {
    String? name,
    String? city,
    String? area,
  });

  /// Changes the name or phone on the signed-in member's own record.
  ///
  /// Both are his to change; the address is not here, because changing it
  /// changes which account this is and needs its own decision.
  Future<Member> updateProfile({String? name, String? phone});

  /// Saves the area the member says he is in, on his own record.
  Future<Member> setMemberArea({required String city, required String area});

  /// The member's own gym. One per person: choosing another replaces it, and
  /// the subscriptions he already holds are not touched.
  Future<Member> setHomeGym({required String memberId, required String gymId});

  /// Leaves the member without a gym. A new account starts here, so nothing he
  /// never chose can be mistaken for his gym.
  Future<Member> clearHomeGym({required String memberId});

  /// The member's current membership, or null when they have none.
  Future<Membership?> membership(String memberId);

  /// Freezes the membership from [start] for [days]. The end date moves by the
  /// paused days, so no paid time is lost.
  Future<Membership> holdMembership({
    required String membershipId,
    required DateTime start,
    required int days,
  });

  /// Ends a hold early. The end date keeps the extension it already gained.
  Future<Membership> resumeMembership({required String membershipId});

  /// Ends the membership now. What was left is not used and not refunded; the
  /// gym's own policy decides money, and the app says so rather than promising.
  Future<Membership> endMembership({required String membershipId});

  /// Members of one gym, for the gym panel screens that come next.
  Future<List<Member>> gymMembers(String gymId);

  /// Buys [planId] at [gymId] for the signed-in member.
  Future<Membership> subscribe({required String gymId, required String planId});

  /// One gym with its branches, amenities and policies, for the profile screen.
  /// One gym with its branches. A closed branch is left out by default: it is
  /// gone from what members can search or subscribe to, while the gym itself
  /// stays exactly as it was. The provider's own view asks for the closed ones.
  Future<GymProfile> gymProfile(String gymId, {bool includeClosed = false});

  /// The plans [gymId] sells today, already priced.
  Future<List<PlanOffer>> planOffers(String gymId);

  /// The gym's own plan list, as the gym wrote it: the editor reads this, so a
  /// plan with no price yet is visible to the person fixing it.
  Future<List<PlanOffer>> gymPlanEditor(String gymId);

  /// Writes one plan the gym sells, to `gyms/{gymId}/plans/{planId}`. The plan
  /// id is the document id: saving the same plan again corrects it.
  Future<PlanOffer> saveGymPlan({required String gymId, required PlanOffer offer});

  /// Removes a plan the gym no longer sells.
  Future<void> deleteGymPlan({required String gymId, required String planId});

  /// The posts a coach wrote on his own profile, newest first.
  Future<List<CoachPost>> coachPosts(String coachId);

  /// Sets this member's reaction on a post, replacing the last one, or takes
  /// it back when he picks the same emoji again. Returns the post as it now
  /// is, so the counts on screen are the counts in the data.
  Future<CoachPost> reactToPost(String postId, String emoji);

  /// The offers [gymId] wrote for itself. Empty when it has written none, and
  /// refused to be written while the platform owner has its offers switch off.
  Future<List<GymOffer>> gymOffers(String gymId);

  /// A gym publishing its own offer. The platform does not write these, and a
  /// sponsored ad is a separate record with a separate owner.
  Future<GymOffer> createGymOffer({
    required String gymId,
    required String title,
    required String subtitle,
    int priceBefore,
    int priceAfter,
    int durationValue,
    OfferDurationUnit durationUnit,
  });

  /// The opening hours each branch set, men's and women's separately.
  Future<List<BranchHours>> branchHours(String gymId);

  /// The gym writing one branch's hours. Refused when the owner has not opened
  /// the opening-hours capability to it.
  Future<BranchHours> setBranchHours({
    required String gymId,
    required String branchId,
    required int menOpen,
    required int menClose,
    int? womenOpen,
    int? womenClose,
  });

  /// Every amenity the app knows how to draw, with its label, so a gym picks
  /// from a real list instead of typing ids.
  Future<List<Amenity>> amenityCatalogue();

  /// The amenities this gym says it has.
  Future<List<Amenity>> gymAmenities(String gymId);

  /// The gym writing its amenities. Refused when the owner has not opened the
  /// amenities capability to it.
  Future<List<Amenity>> setGymAmenities({
    required String gymId,
    required List<String> amenityIds,
  });

  /// The gym's day and month prices as the gym set them, falling back to the
  /// prices it was listed with.
  Future<GymPrices> gymPrices(String gymId);

  /// The gym writing its own prices. Refused when the owner has not opened the
  /// prices capability to it.
  Future<GymPrices> setGymPrices({
    required String gymId,
    required int dayPrice,
    required int monthPrice,
  });

  /// The members whose subscription is close to its last day, for a provider
  /// the owner has opened that capability to. Empty when it is closed.
  Future<List<ExpiringMember>> expiringMembers(String providerId);

  /// A provider's own offers, whatever kind it is: a gym, a coach or a
  /// nutrition specialist. One record, one store, one set of rules.
  Future<List<GymOffer>> providerOffers(String providerId);

  /// A coach or a nutrition specialist publishing an offer. Same record and
  /// the same owner switches as a gym's.
  Future<GymOffer> createProviderOffer({
    required String providerId,
    required String title,
    required String subtitle,
    int priceBefore,
    int priceAfter,
    int durationValue,
    OfferDurationUnit durationUnit,
  });

  Future<void> removeProviderOffer({
    required String providerId,
    required String offerId,
  });

  /// The provider's own profile photo, or null while it has none.
  Future<Uint8List?> providerPhoto(String gymId);

  /// Sets or replaces the provider's own photo. Refused while the owner has
  /// the photo switch closed for that provider.
  Future<void> setProviderPhoto(String gymId, Uint8List? bytes);

  /// The gym taking one of its own offers down.
  Future<void> removeGymOffer({
    required String gymId,
    required String offerId,
  });

  /// The days a member can start [planId] at [branchId], with places left.
  Future<List<StartDateOption>> startDates({
    required String gymId,
    required String branchId,
    required String planId,
  });

  /// Creates the booking. This is the only call that changes state on the
  /// server side; everything else reads.
  Future<Booking> createBooking(BookingRequest request);

  /// Every booking the member has, newest first: current and past.
  Future<List<Booking>> bookings(String memberId);

  /// Cancels a booking that has not started yet.
  Future<Booking> cancelBooking(String bookingId);

  /// The member's profile photo, or null when they have not set one. Today it
  /// is read from the device; a server would answer the same question.
  Future<Uint8List?> profilePhoto();

  /// Stores a new profile photo, or clears it when [bytes] is null.
  Future<void> setProfilePhoto(Uint8List? bytes);

  /// The member's past visits, newest first.
  Future<List<Visit>> visits(String memberId);

  /// Records a visit at the gym door from the member's own card, and returns
  /// the visit it wrote. Attendance is the record itself: the gym's footfall is
  /// this same list counted for the day, not a separate number kept beside it.
  Future<Visit> checkIn({required String gymId, required String gymName});

  Future<List<DoorMember>> findDoorMembers(String gymId, String phoneDigits);

  Future<Visit> receptionCheckIn(String gymId, String bookingId);

  /// Saves the member's rating for one visit.
  Future<void> rateVisit({
    required String visitId,
    required int stars,
    String note,
  });

  // -------------------------------------------------------------------
  // The platform's commission
  // -------------------------------------------------------------------

  /// What the member agreed to about location, and the area he chose. No track
  /// is kept.
  Future<LocationConsent> locationConsent();

  /// Records the member's answer at sign-up. Declining is a real answer: the
  /// app keeps working and the nearby list falls back to its normal order.
  Future<LocationConsent> setLocationConsent({
    required bool granted,
    required String city,
    required String area,
    double? lat,
    double? lng,
  });

  /// Takes one fix from the device and stores it as the member's own location,
  /// which is what the nearby list ranks from. Null means no fix arrived, and
  /// the previous location is untouched. No coordinate is ever typed.
  Future<({double lat, double lng})?> setMemberLocationFromDevice();

  /// A provider's own location, which is what the nearby rule ranks on.
  Future<({double lat, double lng})?> providerLocation(String providerId);

  /// One fix from the device, for a screen that needs a position without
  /// storing it yet (a gym pinning the branch it is applying with). Null means
  /// no fix arrived.
  Future<({double lat, double lng})?> currentDeviceLocation();

  /// Why the last location attempt came back empty, so a screen can say which
  /// of the reasons it was instead of one vague sentence.
  LocationProblem? get lastLocationProblem;

  /// Takes one fix from the device and stores it as the provider's location.
  /// Null means no fix arrived, and the previous location is untouched. This is
  /// the only way a screen sets a location: no coordinate is ever typed.
  Future<({double lat, double lng})?> setProviderLocationFromDevice(
      String providerId);

  /// Sets a provider's own location from known coordinates. Programmatic only:
  /// no screen reaches it.
  Future<void> setProviderLocation({
    required String providerId,
    required double lat,
    required double lng,
  });

  /// The gym's own edits to a branch: the name, address and phone it wrote
  /// over the listed ones. Null fields are left as they were.
  Future<void> updateBranch({
    required String branchId,
    String? name,
    String? address,
    String? phone,
  });

  /// One device fix, stored as the branch's place. Null means no fix arrived
  /// and the previous place is untouched. A coordinate is never typed.
  Future<({double lat, double lng})?> setBranchLocationFromDevice(
      String branchId);

  /// The machines the gym lists for a branch, and adding or removing one.
  Future<List<String>> branchEquipment(String branchId);
  Future<void> addBranchEquipment(String branchId, String item);
  Future<void> removeBranchEquipment(String branchId, String item);

  /// Gyms and coaches ordered for this member. With no location permission the
  /// list is the ordinary order, and says so, rather than coming back empty.
  Future<NearbyResult> nearby();

  /// Both platform-wide numbers together: the commission, and what a gym pays
  /// to be on the platform. Kept side by side and never added together.
  Future<PlatformSettings> platformSettings();

  /// What a gym pays to be on the platform. Platform-wide: every gym pays the
  /// same, and the period is not decided yet. Only the owner sets it.
  Future<PlatformSettings> setGymSubscriptionPrice(int price);

  /// The plans the platform sells a gym. Durations and prices, edited by the
  /// owner; a duration he adds needs no code. Only the owner sets them.
  Future<PlatformSettings> setPlans(List<SubscriptionPlan> plans);

  /// The free period every new account gets, gym, coach and member alike. Zero
  /// days with [openEnded] false clears it. Only the platform owner sets it.
  Future<PlatformSettings> setFreePeriod({
    required int days,
    required bool openEnded,
  });

  /// The commission the owner set, or the labelled example until he sets one.
  Future<PlatformFees> platformFees();

  /// Saves the owner's own numbers: a flat amount, a percentage, both, or
  /// neither. A negative figure is refused, and only the platform owner may
  /// call this.
  Future<PlatformFees> setPlatformFees({
    required int fixed,
    required double percent,
  });

  /// What the platform took against what providers received, across the
  /// charges it recorded.
  Future<PlatformEarnings> platformEarnings();

  // -------------------------------------------------------------------
  // Gym ratings
  // -------------------------------------------------------------------

  /// The subscriptions this member actually held, newest last. The rating rule
  /// reads it: a period that ran out earns a rating, one he ended early does
  /// not.
  Future<List<MemberSubscription>> memberSubscriptions(String memberId);

  /// Ends one purchase the member made, at the gym he made it at.
  ///
  /// The 24-hour window is a rule on the purchase record, and the screen only
  /// offers this inside it; the call itself takes the gym so it can never end
  /// a purchase at a different gym than the one the member is looking at.
  Future<void> cancelPurchase({
    required String gymId,
    required DateTime startedAt,
  });

  /// Why this member may not rate this gym right now. [GymRatingBlock.none]
  /// means he may. The screens ask this instead of deciding for themselves.
  Future<GymRatingBlock> gymRatingBlock(String gymId);

  /// The member's own rating of this gym, or null when he has not left one.
  Future<GymRating?> gymRating(String gymId);

  /// Every rating members left for this gym, newest first.
  Future<List<GymRating>> gymRatings(String gymId);

  /// The platform's thread with one gym, oldest first. Only the platform owner
  /// and that gym can read it.
  Future<List<PlatformChatMessage>> platformThread(String gymId);

  /// Sends one message in that thread. The side is decided by who is signed
  /// in, not by the caller: a gym cannot write as the platform.
  Future<PlatformChatMessage> sendPlatformMessage({
    required String gymId,
    required String body,
  });

  /// Sends one message to one audience. The audience is a single value, so a
  /// send cannot reach gyms and members together.
  Future<Broadcast> sendBroadcast({
    required BroadcastAudience audience,
    required String title,
    required String body,
  });

  /// What the platform has broadcast, newest first.
  Future<List<Broadcast>> broadcasts();

  /// A gym asks to exchange the gold stars it holds for Premium days. The
  /// request carries the star count; the gym never sets the days.
  Future<RedemptionRequest> requestPremiumRedemption({
    required String gymId,
    required int stars,
  });

  /// Every redemption request, newest first, for the platform owner.
  Future<List<RedemptionRequest>> redemptionRequests();

  /// The owner writes what the stars are worth in Premium days and approves.
  /// Only the platform owner may do this.
  Future<RedemptionRequest> approveRedemption({
    required String requestId,
    required int premiumDays,
  });

  /// The gym's own share code: a member who joins with it is attributed to
  /// that gym.
  Future<String> gymShareCode(String gymId);

  /// Who joined with this gym's code, newest first, with the points the gym has
  /// given each of them.
  Future<List<GymShareSignup>> gymShareSignups(String gymId);

  /// Gives one member of that list points from the gym's own rules, and
  /// returns their new total.
  Future<int> rewardGymShareMember({
    required String gymId,
    required String email,
    required int points,
  });

  /// The points entries this member has from gyms, newest first: what each
  /// gym gave him, when, and the gym it came from.
  Future<List<GymPointsEntry>> memberGymPointEntries();

  /// What this member has been given by the gym whose code he joined with.
  Future<int> memberGymPoints(String email);

  /// Every rating on the platform, newest first, for the owner's review.
  Future<List<GymRating>> allGymRatings();

  /// Removes a rating. The platform owner's action, not the gym's: a removed
  /// rating stops appearing on the gym's page.
  Future<void> removeGymRating(String ratingId);

  /// Records the member's rating. Refused by the same rule [gymRatingBlock]
  /// reports, so a rating that breaks it cannot land even if a screen asks.
  Future<GymRating> rateGym({
    required String gymId,
    required int stars,
    String note,
  });

  /// The gym answers a review on its own page. Empty text takes the answer
  /// back, so a gym that wrote the wrong thing can undo it.
  Future<GymRating> replyToGymRating({
    required String ratingId,
    required String reply,
  });

  // -------------------------------------------------------------------
  // Training
  // -------------------------------------------------------------------

  /// The training tab in one read: categories, today's session, the streak.
  Future<TrainingFeed> trainingFeed();

  Future<void> saveWorkoutResult(String memberId, WorkoutResult result);

  Future<List<WorkoutResult>> workoutHistory(String memberId);

  /// One workout with its exercises, for the detail screen.
  Future<Workout> workout(String workoutId);

  /// Records a finished set, and returns the workout as it now stands.
  Future<Workout> logSet({
    required String workoutId,
    required String exerciseId,
  });

  // -------------------------------------------------------------------
  // Entitlements
  // -------------------------------------------------------------------

  /// What this member may open right now. The screens ask this instead of
  /// deciding for themselves, so the free/premium line lives in one place.
  Future<Entitlements> entitlements();

  /// Turns a grant on. In this build it only moves the mock; once the gateway
  /// is chosen this is where a completed purchase lands.
  Future<void> activateGrant(Grant grant);

  /// Takes a grant back. Demo only, like [activateGrant]: the server owns what
  /// a member has paid for.
  Future<void> revokeGrant(Grant grant);

  // -------------------------------------------------------------------
  // Chat
  // -------------------------------------------------------------------

  /// Threads the member may open: one per provider they are subscribed to, and
  /// no others. A provider the member has no subscription with has no thread,
  /// so the list itself is the permission check.
  Future<List<ChatThread>> chatThreads();

  /// The messages in one thread, oldest first.
  Future<List<ChatMessage>> chatMessages(String threadId);

  /// Sends a text message. Refused when the member has no subscription with
  /// the provider on the other end, the same way the nutrition plan refuses a
  /// write from the member side.
  Future<ChatMessage> sendChatMessage({
    required String threadId,
    required String body,
  });

  /// Marks the provider's messages in a thread as read by the member.
  Future<void> markChatRead(String threadId);

  /// The gym's side of the same threads: one per member whose subscription to
  /// this gym is running. A member whose membership ended has no thread, so
  /// the list is the gate.
  Future<List<ChatThread>> gymChatThreads(String gymId);

  /// The messages in one of those threads, oldest first.
  Future<List<ChatMessage>> gymChatMessages(String threadId);

  /// The gym writes to a member it is subscribed to. Refused when that
  /// membership has ended, the same way the member's side is.
  Future<ChatMessage> sendGymChatMessage({
    required String threadId,
    required String body,
  });

  /// Sends one of the gym's offers into the thread as a message the member can
  /// read, carrying the offer's id.
  Future<ChatMessage> sendGymOfferInChat({
    required String threadId,
    required String offerId,
  });

  // -------------------------------------------------------------------
  // Nutrition
  // -------------------------------------------------------------------

  /// Today's calories, macros and meals.
  Future<NutritionDay> nutritionDay();

  /// Switches the goal and returns the day recomputed against the new target.
  Future<NutritionDay> setNutritionGoal(GoalType type);

  /// Verified providers, optionally narrowed to one specialty.
  /// The gym owner's dashboard for one gym.
  Future<GymDashboard> gymDashboard(String gymId);

  /// One provider's day and month, for the coach and nutritionist
  /// dashboards. Reads the same subscriptions the member side writes.
  Future<ProviderDashboard> providerDashboard(String providerId);

  /// The platform from the inside: the review queue, the paying providers and
  /// the promoted slot.
  Future<AdminDashboard> adminDashboard();

  /// What each provider has paid the platform, and the code that ties the
  /// payment to the account. The money moves outside the app.
  Future<List<ProviderBilling>> providerBilling();

  /// Records the provider's own reference for the transfer he sent.
  Future<ProviderBilling> setProviderCode({
    required String providerId,
    required String code,
  });

  /// Activates the account for a number of days from today. Per provider by
  /// default; a branch id records the narrower case.
  Future<ProviderBilling> activateProvider({
    required String providerId,
    required int days,
    String? branchId,
  });

  Future<List<PlatformHit>> searchPlatform(String term);

  /// The provider accounts the admin has invited, newest first.
  Future<List<ProviderInvite>> providerInvites();

  /// A member puts their gym up for review from inside the app.
  ///
  /// The application is written with the signed-in account's own address, so
  /// approving it is what creates that account's provider door. Nothing about
  /// the applicant is visible to members until the admin approves.
  Future<ProviderApplication> applyForGym({
    required String gymName,
    required String area,
    required String phone,
    required String note,
    double? lat,
    double? lng,
  });

  /// A provider of any kind applies from inside the app. The answers are the
  /// questions his own kind is asked, so the queue shows the admin what the
  /// applicant was actually asked rather than a shared form with blanks.
  Future<ProviderApplication> applyAsProvider({
    required ProviderKind kind,
    required String name,
    required String area,
    required String phone,
    required Map<String, String> answers,
    String note = '',
    double? lat,
    double? lng,
  });

  /// Creates a provider account and sends its invite. The address is the
  /// account: whoever signs up with it lands on the provider's own dashboard.
  Future<ProviderInvite> inviteProvider({
    required String name,
    required String email,
    required String phone,
    required ProviderKind kind,
    required String placement,
  });

  /// The provider registered with this mobile number, added to the owner's
  /// list by that number. Refused plainly when no provider matches: a number
  /// that matches nothing must not create an empty record.
  Future<ManagedProvider> addProviderByPhone(String phone);

  /// The provider an address belongs to, or null for an ordinary member. Used
  /// at sign-in to decide which app the account opens.
  Future<ProviderInvite?> providerFor(String email);

  /// Lets an applicant in, or turns them away. Approving is what makes a
  /// provider account exist at all.
  Future<AdminDashboard> reviewApplication({
    required String applicationId,
    required bool approve,
  });

  /// Whether the platform has this provider's dashboard open right now. With
  /// it closed the provider does not see the dashboard at all.
  Future<bool> providerAccessOpen(String providerId);

  /// Switches a provider off or back on. A suspended provider's dashboard is
  /// closed and their listing disappears from member search.
  Future<AdminDashboard> setProviderSuspended({
    required String providerId,
    required bool suspended,
  });

  // ---- nutrition follow-up ----------------------------------------------
  // The subscription is the gate for everything below it.

  /// The member's subscription with one nutritionist, or null when they have
  /// not subscribed. Null means the nutrition area does not exist for them.
  Future<NutritionSubscription?> nutritionSubscription(String providerId);

  /// Subscribes the member to a nutritionist. Nothing else is possible before
  /// this call succeeds.
  Future<NutritionSubscription> subscribeToNutrition(String providerId);

  /// The intake form, or null when there is no subscription or the provider
  /// has not opened it yet.
  Future<IntakeForm?> intake({
    required String memberId,
    required Actor as,
  });

  /// Opens the intake for a subscribed member. Provider side only.
  Future<IntakeForm> openIntake(String memberId);

  /// Submits the intake. Member side only: a provider filling in a member's
  /// answers is refused the same way a member writing a plan is.
  Future<IntakeForm> submitIntake(IntakeForm form, {required Actor as});

  /// One provider as the owner's page shows them, with their branches.
  Future<ProviderDetail> providerDetail(String providerId);

  /// Switches one of a provider's grants on or off. This is the owner's switch,
  /// and the provider's own screens read it rather than trusting themselves.
  Future<AdminDashboard> setProviderGrant({
    required String providerId,
    required String grant,
    required bool enabled,
  });

  /// The gym sends its live offer to one member whose subscription is close
  /// to its last day. It lands in that member's in-app inbox: no push, no
  /// server, and nothing is sent to a member the gym cannot see.
  Future<AppNotice> sendOfferToExpiringMember({
    required String gymId,
    required String memberId,
  });

  /// What each branch is allowed, per branch id. A grant missing from a
  /// branch's row means the branch adds no restriction of its own.
  Future<Map<String, Map<String, bool>>> branchGrants(String gymId);

  /// The gym narrowing what one branch may do. A branch can only narrow: the
  /// owner's grant to the gym always wins.
  Future<Map<String, bool>> setBranchGrant({
    required String gymId,
    required String branchId,
    required String grant,
    required bool enabled,
  });

  /// What [grant] actually means at one branch: the gym's grant AND the
  /// branch's. This is the only answer a screen may act on.
  Future<bool> branchCapability({
    required String gymId,
    required String branchId,
    required String grant,
  });

  /// Opens or closes one branch. Closing never cancels, transfers or refunds
  /// anything by itself.
  Future<AdminDashboard> setBranchOpen({
    required String gymId,
    required String branchId,
    required bool open,
  });

  /// Puts a provider in the promoted slot, or takes them out of it.
  Future<AdminDashboard> setPromoted({
    required String entryId,
    required bool promoted,
  });

  Future<List<Coach>> coaches({CoachSpecialty? specialty});

  Future<Coach?> coach(String id);

  /// A coach's photo, or null when he has not added one. A card shows his
  /// initials rather than a stock portrait.
  Future<Uint8List?> coachPhoto(String coachId);

  /// The coach adds his own photo.
  Future<void> setCoachPhoto(String coachId, Uint8List bytes);

  /// The wide picture at the top of a provider's page. Null until he sets one:
  /// the page shows a tinted band, never a stock photo of a stranger.
  Future<Uint8List?> providerCover(String providerId);

  Future<void> setProviderCover(String providerId, Uint8List bytes);

  /// The photos on a gym's page, in the gym's own order, and which one it made
  /// the cover.
  Future<GymGallery> gymGallery(String gymId);

  /// Writes a gym's gallery back whole: the same order and the same cover.
  ///
  /// One call rather than add, remove, move and set-cover: the gallery is one
  /// record, and a half-applied reorder would leave a gym's page showing an
  /// order it never chose.
  Future<void> saveGymGallery(String gymId, GymGallery gallery);

  /// What the gym's own booking records say about it: members now, growth,
  /// the branches they are spread over, and who came back. Counted from
  /// records, never estimated.
  Future<GymAnalytics> gymAnalytics(String gymId);

  /// The picture a gym's page opens on: the cover it chose from its gallery,
  /// else the single cover it uploaded, else the app's own band.
  Future<Uint8List?> gymCover(String gymId);

  /// The words the provider set on his own page: name, short line, bio.
  ///
  /// Empty when he has never changed them, in which case the page shows the
  /// record it was seeded with.
  Future<ProviderText> providerText(String providerId);

  /// Writes those words. The same record a member reads on that page.
  Future<void> setProviderText(
    String providerId, {
    String? name,
    String? headline,
    String? bio,
  });

  /// Writes the chips on his page: what he works on.
  Future<void> setProviderTags(String providerId, List<String> tags);

  /// The member's confirmed InBody weigh-ins, oldest first.
  ///
  /// Nothing reaches this list from a camera: a reading is saved here only
  /// after the member has seen its numbers on the confirmation screen.
  Future<List<InBodyReading>> inBodyReadings(String memberId);

  /// Saves one confirmed reading into the member's own history.
  Future<void> saveInBodyReading(InBodyReading reading);

  /// Who he wants his readings to reach, and how often. Empty until he picks.
  Future<InBodyShareChoice> inBodyShare(String memberId);

  /// Remembers that choice. It is his standing answer, not a delivery.
  Future<void> inBodyShareSave(String memberId, InBodyShareChoice choice);

  /// The gym's entry log, newest first. Written only by the door.
  Future<List<GymEntry>> gymEntries(String gymId);

  /// Which dashboard tabs the platform has turned on for this gym.
  Future<GymDashTabSettings> gymTabs(String gymId);

  /// The same, written by the platform side only.
  Future<void> setGymTabs(String gymId, GymDashTabSettings settings);

  /// What he is working towards: his own two numbers.
  Future<MemberGoal> memberGoal(String memberId);

  /// Saves them. Nothing is filled in for him.
  Future<void> memberGoalSave(String memberId, MemberGoal goal);

  /// The reviews behind a provider's stars, newest first.
  Future<List<CoachReview>> coachReviews(String coachId);

  /// Every star count members have left for a coach. Empty means nobody has
  /// rated him yet, and the card says so instead of showing a figure.
  Future<List<int>> coachRatings(String coachId);

  /// A member rates a coach he trained with.
  Future<void> rateCoach(String coachId, int stars, {String note = ''});

  /// Whether this member may rate this provider at all: a coach he has finished
  /// a session with, or a gym he has visited or holds a membership at. A member
  /// who has never used a provider does not get to leave him stars.
  Future<bool> canRateProvider(String providerId);

  /// What this coach sells: a single session or a pack.
  Future<List<CoachSessionOffer>> coachSessionOffers(String coachId);

  /// The meal plans on offer.
  Future<List<MealPlan>> mealPlans();

  /// The plan written for one member. The target comes from that member's own
  /// sheet, so two members never read the same plan.
  Future<WeeklyPlan> weeklyPlan(String memberId);

  /// Writes the plan back. Provider side only: a member writing their own plan
  /// is refused, the same way the nutrition plan refuses edits from the member.
  Future<WeeklyPlan> saveWeeklyPlan(WeeklyPlan plan);

  /// The month's measurement sheet, with the weeks already filled in.
  Future<MeasurementSheet> measurements();

  /// Records this week's numbers and returns the sheet as it now stands.
  Future<MeasurementSheet> saveMeasurements(Map<MeasurePoint, double> values);

  /// The nutritionist's members: who has sent this week's numbers and who has
  /// not. Provider side only.
  Future<List<MemberSheet>> memberSheets();

  /// Sends this week's measurement reminder to one member.
  Future<void> remindMeasurements(String memberId);

  /// This week's food log, as the member wrote it.
  Future<FoodLog> foodLog();

  /// Adds one line to the food log and returns the log as it now stands.
  Future<FoodLog> addFoodLogEntry({
    required String day,
    required String meal,
    required String what,
    required String portion,
    required String note,
    required int kcal,
  });

  /// Marks a meal eaten or not, and returns the day as it now stands.
  Future<NutritionDay> setMealDone({
    required String mealId,
    required bool done,
  });
}

/// Filter state for the gym list. Immutable: the screen swaps in a new one.
class GymQuery {
  const GymQuery({
    this.search = '',
    this.maxMonthPrice,
    this.maxKm,
    this.trainerOnly = false,
    this.womenOnly = false,
    this.openNowOnly = false,
    this.minRating,
    this.favouritesOnly = false,
    this.favouriteIds = const <String>{},
    this.amenityIds = const <String>{},
  });

  final String search;
  final int? maxMonthPrice;
  final double? maxKm;
  final bool trainerOnly;
  final bool womenOnly;
  final bool openNowOnly;
  final double? minRating;
  final bool favouritesOnly;
  final Set<String> favouriteIds;

  /// Facilities the member asked for, by amenity id. A gym has to have all of
  /// them: picking a pool and a sauna means both, not either.
  final Set<String> amenityIds;

  /// How many filters beyond the search box are on, for the "فلتر · n" chip.
  int get activeCount {
    int n = 0;
    if (maxMonthPrice != null) n++;
    if (maxKm != null) n++;
    if (trainerOnly) n++;
    if (womenOnly) n++;
    if (openNowOnly) n++;
    if (minRating != null) n++;
    if (favouritesOnly) n++;
    if (amenityIds.isNotEmpty) n++;
    return n;
  }

  GymQuery copyWith({
    String? search,
    int? maxMonthPrice,
    double? maxKm,
    bool? trainerOnly,
    bool? womenOnly,
    bool? openNowOnly,
    double? minRating,
    bool? favouritesOnly,
    Set<String>? favouriteIds,
    Set<String>? amenityIds,
    bool clearMaxPrice = false,
    bool clearMaxKm = false,
    bool clearMinRating = false,
  }) {
    return GymQuery(
      search: search ?? this.search,
      maxMonthPrice:
          clearMaxPrice ? null : (maxMonthPrice ?? this.maxMonthPrice),
      maxKm: clearMaxKm ? null : (maxKm ?? this.maxKm),
      trainerOnly: trainerOnly ?? this.trainerOnly,
      womenOnly: womenOnly ?? this.womenOnly,
      openNowOnly: openNowOnly ?? this.openNowOnly,
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      favouritesOnly: favouritesOnly ?? this.favouritesOnly,
      favouriteIds: favouriteIds ?? this.favouriteIds,
      amenityIds: amenityIds ?? this.amenityIds,
    );
  }
}

/// A paid placement in the banner carousel.
class PromoBanner {
  const PromoBanner({
    required this.id,
    required this.kicker,
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.owner,
    required this.ownerId,
  });

  final String id;
  final String kicker;
  final String title;
  final String subtitle;
  final String cta;

  /// Who placed the banner. Same rule as an offer: the tap opens the owner.
  final OfferOwner owner;
  final String ownerId;

  bool get opensProfile =>
      owner != OfferOwner.gym && owner != OfferOwner.platform;
}

/// Who placed an offer. A card belongs to whatever put it there, and a tap
/// opens that owner: a gym, a coach or a nutritionist.
///
/// [platform] is the platform's own inventory. The member's home carousel is
/// the platform's alone: no gym, coach or supplement company places anything
/// there. A provider's own page is where its own ads live.
enum OfferOwner { platform, gym, coach, nutritionist }

/// A card in the "today's offers" row.
class Offer {
  const Offer({
    required this.id,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.owner,
    required this.ownerId,
  });

  final String id;
  final String badge;
  final String title;
  final String subtitle;
  final OfferOwner owner;

  /// The gym id, coach id or nutritionist id that placed this card.
  final String ownerId;

  /// A provider's card opens that provider; a platform card opens nothing by
  /// itself, and the paid placement on the home page has its own record.
  bool get opensProfile =>
      owner != OfferOwner.gym && owner != OfferOwner.platform;
}

/// The member's last check-in, used by the rating strip.
class RecentVisit {
  const RecentVisit({required this.gymName, required this.timeLabel});

  final String gymName;
  final String timeLabel;
}

/// One payload for the home screen.
class HomeFeed {
  const HomeFeed({
    required this.areaLabel,
    required this.cityLabel,
    required this.gyms,
    required this.nearbyCount,
    required this.banners,
    required this.offers,
    required this.member,
    this.membership,
    this.recentVisit,
    this.searchCoaches = const <Coach>[],
  });

  final String areaLabel;
  final String cityLabel;
  final List<Gym> gyms;

  /// How many gyms the nearby list would rank for him, counted over every gym
  /// we can measure, not over the filtered list. A chip that counts the
  /// filtered result changes its number when another chip is tapped, which
  /// reads as a bug because it is one.
  final int nearbyCount;

  final List<PromoBanner> banners;
  final List<Offer> offers;

  /// Trainers and nutritionists matching the search term. The home's field
  /// used to search gyms only, so a member could not find a person by name.
  final List<Coach> searchCoaches;
  final Member member;
  final Membership? membership;
  final RecentVisit? recentVisit;

  /// The same feed with a different gym list, used when the real gyms are
  /// merged in after the demo feed has already been built.
  HomeFeed withGyms(List<Gym> rows, {int? nearbyCount}) => HomeFeed(
        areaLabel: areaLabel,
        cityLabel: cityLabel,
        gyms: rows,
        nearbyCount: nearbyCount ?? this.nearbyCount,
        banners: banners,
        offers: offers,
        member: member,
        membership: membership,
        recentVisit: recentVisit,
        searchCoaches: searchCoaches,
      );
}

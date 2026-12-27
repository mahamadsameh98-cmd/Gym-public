/// The fixed set a gym row may wear.
enum GymBadge { none, paid, isNew }

/// The label for a gym's badge, or null when it carries none.
String? gymBadgeLabel(Gym g, {bool topRated = false}) {
  switch (g.badge) {
    case GymBadge.paid:
      return 'مميز';
    case GymBadge.isNew:
      return 'جديد';
    case GymBadge.none:
      return topRated ? 'الأعلى تقييمًا' : null;
  }
}

/// A gym's money rules. They live on the gym, not on a screen, because the
/// answer to "what happens to the days and the money when I stop" is the gym's
/// to set, and a member may be looking at a gym whose rules differ from the
/// one next door. Both values below are the platform default until a gym sets
/// its own.
///
/// AWAITING THE USER'S DECISION: he has not said what happens to the remaining
/// days or the money when a member ends a subscription, nor what the
/// cancellation window is. These two defaults stand in for his answer. When he
/// gives it, it changes here once and every screen that prints it follows.
class CancellationPolicy {
  const CancellationPolicy({
    this.freeCancelHours = 24,
    this.refundOnEnd = false,
  });

  /// How long before the first day a member can cancel and still get it all
  /// back.
  final int freeCancelHours;

  /// Whether ending a running subscription returns the unused part of it.
  final bool refundOnEnd;

  static const CancellationPolicy standard = CancellationPolicy();
}

/// A gym as the customer app sees it. Prices are monthly unless named.
/// A row read from the database, or a seeded row the demo build ships with.
enum GymOrigin { real, demo }

class Gym {
  const Gym({
    required this.id,
    required this.name,
    required this.specialties,
    required this.rating,
    required this.reviews,
    required this.distanceKm,
    required this.dayPrice,
    required this.monthPrice,
    this.badge = GymBadge.none,
    this.hasTrainer = false,
    this.womenOnly = false,
    this.openNow = true,
    this.capacity = 0,
    this.insideNow = 0,
    this.cancellation = CancellationPolicy.standard,
    this.origin = GymOrigin.demo,
  });

  final String id;
  final String name;

  /// e.g. "حديد · كارديو · كروس فيت"
  final String specialties;
  final double rating;
  final int reviews;
  final double distanceKm;
  final int dayPrice;
  final int monthPrice;

  /// The same gym with the words its account set on its own page.
  Gym copyWithText({String? name, String? specialties}) => Gym(
        id: id,
        name: name ?? this.name,
        specialties: specialties ?? this.specialties,
        rating: rating,
        reviews: reviews,
        distanceKm: distanceKm,
        dayPrice: dayPrice,
        monthPrice: monthPrice,
        badge: badge,
        hasTrainer: hasTrainer,
        womenOnly: womenOnly,
        openNow: openNow,
        capacity: capacity,
        insideNow: insideNow,
        cancellation: cancellation,
        origin: origin,
      );

  /// The same gym with prices the gym itself set.
  Gym copyWithPrices({int? dayPrice, int? monthPrice}) => Gym(
        id: id,
        name: name,
        specialties: specialties,
        rating: rating,
        reviews: reviews,
        distanceKm: distanceKm,
        dayPrice: dayPrice ?? this.dayPrice,
        monthPrice: monthPrice ?? this.monthPrice,
        badge: badge,
        hasTrainer: hasTrainer,
        womenOnly: womenOnly,
        openNow: openNow,
        capacity: capacity,
        insideNow: insideNow,
        cancellation: cancellation,
        origin: origin,
      );

  /// Where this row came from. A demo row says it is demo on its face, and a
  /// row read from the database says nothing: a member must never mistake the
  /// seeded list for the gyms that actually exist on the platform.
  final GymOrigin origin;

  /// The one badge a row may carry. Paid placement and "new" are facts about
  /// the gym; the ranking is computed from the list, never seeded, so two gyms
  /// cannot both claim it. A category belongs in [specialties] and an amenity
  /// is an icon, not a badge.
  final GymBadge badge;
  final bool hasTrainer;
  final bool womenOnly;
  final bool openNow;
  final int capacity;
  final int insideNow;

  /// This gym's own cancellation and ending rules.
  final CancellationPolicy cancellation;

  /// How full the gym is right now, 0..1.
  double get occupancy {
    if (capacity <= 0) {
      return 0;
    }
    return (insideNow / capacity).clamp(0.0, 1.0).toDouble();
  }

  /// Distance line shown on the card.
  String get distanceLabel => '${distanceKm.toStringAsFixed(1)} كم';
}

/// One branch of a gym: the place a member actually walks into.
class GymBranch {
  const GymBranch({
    required this.id,
    required this.name,
    required this.address,
    required this.area,
    required this.distanceKm,
    required this.opensAt,
    required this.closesAt,
    this.openNow = true,
    this.capacity = 0,
    this.insideNow = 0,
    this.phone = '',
    this.womenHours = '',
    this.lat,
    this.lng,
  });

  final String id;
  final String name;
  final String address;
  final String area;
  final double distanceKm;
  final String opensAt;
  final String closesAt;
  final bool openNow;
  final int capacity;
  final int insideNow;
  final String phone;

  /// The branch's women's window, when it runs one. Empty means it does not.
  final String womenHours;

  /// The branch's own pin, once somebody has verified it. Null means nobody
  /// has, and the app says so by not offering a map link that would be a
  /// guess. It is never filled in with an invented coordinate.
  final double? lat;
  final double? lng;

  bool get hasVerifiedPin => lat != null && lng != null;

  /// How full this branch is right now, 0..1.
  double get occupancy {
    if (capacity <= 0) {
      return 0;
    }
    return (insideNow / capacity).clamp(0.0, 1.0).toDouble();
  }

  String get distanceLabel => '${distanceKm.toStringAsFixed(1)} كم';

  String get hoursLabel => '$opensAt - $closesAt';

  GymBranch copyWithHours(
          {required String opensAt,
          required String closesAt,
          String? womenHours}) =>
      GymBranch(
        id: id,
        name: name,
        address: address,
        area: area,
        distanceKm: distanceKm,
        opensAt: opensAt,
        closesAt: closesAt,
        openNow: openNow,
        capacity: capacity,
        insideNow: insideNow,
        phone: phone,
        womenHours: womenHours ?? this.womenHours,
        lat: lat,
        lng: lng,
      );

  String get occupancyLabel => 'داخل الفرع دلوقتي $insideNow من $capacity';
}

/// Something a gym offers besides the floor: sauna, classes, parking.
class Amenity {
  const Amenity({required this.id, required this.label});

  final String id;
  final String label;
}

/// Everything the gym profile screen needs about one gym.
class GymProfile {
  const GymProfile({
    required this.gym,
    required this.about,
    required this.branches,
    required this.amenities,
    this.policies = const <String>[],
    this.gymType = '',
    this.contactPhone = '',
    this.socialUrl = '',
  });

  final Gym gym;
  final String about;
  final List<GymBranch> branches;
  final List<Amenity> amenities;
  final List<String> policies;

  /// What kind of place it is, in the gym's own words: a bodybuilding floor, a
  /// CrossFit box, a women-only studio. Empty until the gym writes it, and the
  /// page draws nothing for an empty one rather than guessing from its
  /// specialties.
  final String gymType;

  /// A number for the gym itself, as opposed to the number of one branch.
  /// Empty until the gym gives one: the branch numbers are the branches'.
  final String contactPhone;

  /// The gym's own page elsewhere, when it has one. Empty means none, and the
  /// page shows no link to a place nobody confirmed.
  final String socialUrl;

  /// The same profile with the words the gym's account set on its page.
  GymProfile copyWithText({String? name, String? specialties, String? about}) =>
      GymProfile(
        gym: gym.copyWithText(name: name, specialties: specialties),
        about: about ?? this.about,
        branches: branches,
        amenities: amenities,
        policies: policies,
        gymType: gymType,
        contactPhone: contactPhone,
        socialUrl: socialUrl,
      );

  int get insideNow =>
      branches.fold<int>(0, (int sum, GymBranch b) => sum + b.insideNow);

  int get capacity =>
      branches.fold<int>(0, (int sum, GymBranch b) => sum + b.capacity);

  GymBranch? get nearestBranch {
    if (branches.isEmpty) {
      return null;
    }
    GymBranch best = branches.first;
    for (final GymBranch b in branches) {
      if (b.distanceKm < best.distanceKm) {
        best = b;
      }
    }
    return best;
  }
}

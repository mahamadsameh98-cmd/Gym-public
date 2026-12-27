import 'coach_session.dart';

/// The two provider types the member can browse from the training side.
enum CoachSpecialty { coach, nutritionist }

extension CoachSpecialtyInfo on CoachSpecialty {
  String get label {
    switch (this) {
      case CoachSpecialty.coach:
        return 'مدرب';
      case CoachSpecialty.nutritionist:
        return 'أخصائي تغذية';
    }
  }

  String get plural {
    switch (this) {
      case CoachSpecialty.coach:
        return 'مدربين';
      case CoachSpecialty.nutritionist:
        return 'أخصائيين تغذية';
    }
  }
}

/// A provider the member can read about and book. Providers apply from inside
/// the app and only show up here once the admin has verified their papers.
/// Whether a row is the app's own seed or a real provider from the database.
enum ProviderOrigin { real, demo }

class Coach {
  const Coach({
    required this.id,
    required this.name,
    required this.specialty,
    required this.headline,
    required this.bio,
    required this.area,
    // A coach has no rating until members give him one. The field stays so
    // the card can carry a number, but nothing seeds it: a rating nobody gave
    // is a lie on a card his livelihood depends on.
    this.rating = 0,
    this.reviews = 0,
    required this.years,
    required this.pricePerSession,
    this.monthlyPrice = 0,
    required this.tags,
    required this.certificates,
    this.verified = true,
    this.policy = CoachPolicy.standard,
    this.promoted = false,
    this.origin = ProviderOrigin.demo,
  });

  /// Where this row came from. A seeded row says it is seeded on its face; a
  /// row read from the database says nothing. Same rule as a gym's.
  final ProviderOrigin origin;

  /// Paid placement: he sits above the star order and the card says so. It is
  /// the same placement a gym buys, and it is the only thing that reorders the
  /// list — a promoted card never changes anyone's rating.
  final bool promoted;

  /// The same coach with the words he set on his own page. Only the three the
  /// provider edits change; everything else is his record as seeded.
  Coach copyWithText({
    String? name,
    String? headline,
    String? bio,
    List<String>? tags,
  }) =>
      Coach(
        id: id,
        name: name ?? this.name,
        specialty: specialty,
        headline: headline ?? this.headline,
        bio: bio ?? this.bio,
        area: area,
        rating: rating,
        reviews: reviews,
        years: years,
        pricePerSession: pricePerSession,
        monthlyPrice: monthlyPrice,
        tags: tags ?? this.tags,
        certificates: certificates,
        verified: verified,
        policy: policy,
        promoted: promoted,
        origin: origin,
      );

  final String id;
  final String name;
  final CoachSpecialty specialty;

  /// One line under the name, e.g. "تنشيف وزيادة عضل".
  final String headline;
  final String bio;
  final String area;
  final double rating;
  final int reviews;
  final int years;
  final int pricePerSession;

  /// The monthly subscription a nutritionist sells. Nutrition has no session
  /// to book: everything on that side hangs off the subscription, so this is
  /// the only figure the member sees on a nutritionist's profile. Zero for a
  /// coach.
  final int monthlyPrice;
  final List<String> tags;

  /// What the admin checked before the account was enabled.
  final List<String> certificates;
  final bool verified;

  /// The same coach with the rating recomputed from real member ratings. The
  /// seeded value is never shown: the data layer overwrites it on the way out.
  Coach withRating({required double rating, required int reviews}) {
    return Coach(
      id: id,
      name: name,
      specialty: specialty,
      headline: headline,
      bio: bio,
      area: area,
      rating: rating,
      reviews: reviews,
      years: years,
      pricePerSession: pricePerSession,
      monthlyPrice: monthlyPrice,
      tags: tags,
      certificates: certificates,
      verified: verified,
      policy: policy,
      promoted: promoted,
    );
  }

  /// This coach's own cancellation and approval rules.
  final CoachPolicy policy;
}


/// One member's review of one provider: the stars, who left them, and what they
/// said. A rating is a number nobody can attribute; a review is the thing a
/// member reads before he pays.
class CoachReview {
  const CoachReview({
    required this.id,
    required this.providerId,
    required this.memberName,
    this.memberId = '',
    required this.stars,
    required this.at,
    this.note = '',
  });

  final String id;
  final String providerId;
  final String memberName;

  /// Who left it. The display name is what other members read; the id is what
  /// makes a review his own, so rating again edits his review instead of
  /// adding a second one, and so a provider can be told apart from a stranger.
  final String memberId;
  final int stars;
  final DateTime at;
  final String note;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'memberId': memberId,
        'memberName': memberName,
        'stars': stars,
        'at': at.toIso8601String(),
        'note': note,
      };

  static CoachReview? fromJson(String providerId, Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? id = raw['id'];
    final Object? stars = raw['stars'];
    if (id is! String || stars is! int || stars < 1 || stars > 5) {
      return null;
    }
    return CoachReview(
      id: id,
      providerId: providerId,
      memberId: raw['memberId'] is String ? raw['memberId'] as String : '',
      memberName: raw['memberName'] is String
          ? raw['memberName'] as String
          : 'عضو',
      stars: stars,
      at: DateTime.tryParse(raw['at'] is String ? raw['at'] as String : '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      note: raw['note'] is String ? raw['note'] as String : '',
    );
  }
}

import 'dart:math';

/// A gym or a coach the member could go to, with the two facts the nearby list
/// ranks on.
enum NearbyKind { gym, coach }

class NearbyItem {
  const NearbyItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.rating,
    this.distanceKm,
    this.lat,
    this.lng,
  });

  final String id;
  final String name;
  final NearbyKind kind;

  /// The rating members gave it.
  final double rating;

  /// How far it is from where the member said he is. Null when the place has
  /// no location of its own: an unlocated gym is not ranked by a guessed
  /// distance.
  final double? distanceKm;

  /// Where the place actually is, when it has a pin of its own. A place with
  /// no pin is left off the map rather than dropped at the centre of Cairo.
  final double? lat;
  final double? lng;

  bool get hasPin => lat != null && lng != null;
}

/// The one rule the nearby list orders by: distance and rating together, with
/// the higher rating moving up.
///
/// Both inputs are visible in [score], and how much a rating point is worth in
/// kilometres is [ratingWeightKm], a named setting rather than a number buried
/// in a comparator. Raise it and rating counts for more; set it to zero and the
/// list is distance alone.
class NearbyRanking {
  const NearbyRanking._();

  /// One rating point is worth this many kilometres: a 4.9-rated gym 7 km away
  /// sorts above a 4.4-rated one 5 km away, but not above one next door.
  static const double ratingWeightKm = 1.5;

  /// Lower is nearer or better rated. Both terms are in kilometres, so the
  /// weight above is the only judgement in the number.
  static double score(NearbyItem item) =>
      (item.distanceKm ?? double.infinity) - ratingWeightKm * item.rating;

  /// Places with no location keep their given order at the end, rather than
  /// being ranked on a distance nobody measured.
  static List<NearbyItem> order(List<NearbyItem> items) {
    final List<NearbyItem> located = <NearbyItem>[
      for (final NearbyItem i in items)
        if (i.distanceKm != null) i,
    ]..sort((NearbyItem a, NearbyItem b) => score(a).compareTo(score(b)));
    return <NearbyItem>[
      ...located,
      for (final NearbyItem i in items)
        if (i.distanceKm == null) i,
    ];
  }
}

/// What the member agreed to, and where he said he is.
///
/// The chosen area is stored, not a track: the app does not keep a history of
/// where he has been, and it does not read the position again after sign-up
/// except when he opens the nearby list.
class LocationConsent {
  const LocationConsent({
    required this.granted,
    this.city = '',
    this.area = '',
    this.lat,
    this.lng,
  });

  final bool granted;
  final String city;
  final String area;

  /// The position the consent was given at. One point, kept once: no track.
  final double? lat;
  final double? lng;

  bool get hasPosition => lat != null && lng != null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'granted': granted,
        'city': city,
        'area': area,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
      };

  static LocationConsent fromJson(Map<String, dynamic> json) => LocationConsent(
        granted: json['granted'] == true,
        city: json['city'] is String ? json['city'] as String : '',
        area: json['area'] is String ? json['area'] as String : '',
        lat: json['lat'] is num ? (json['lat'] as num).toDouble() : null,
        lng: json['lng'] is num ? (json['lng'] as num).toDouble() : null,
      );
}

/// What the nearby list got, and whether it could rank it.
class NearbyResult {
  const NearbyResult({required this.items, required this.ranked, this.area = ''});

  final List<NearbyItem> items;

  /// False when the member has not agreed to location: the items are in the
  /// app's ordinary order, not a ranking.
  final bool ranked;
  final String area;
}

/// Distance between two points on the earth, in kilometres.
///
/// One function, so a gym's branch and a coach's own pin are measured the same
/// way.
double distanceKmBetween({
  required double fromLat,
  required double fromLng,
  required double toLat,
  required double toLng,
}) {
  const double earthKm = 6371;
  double rad(double d) => d * 3.141592653589793 / 180;
  final double dLat = rad(toLat - fromLat);
  final double dLng = rad(toLng - fromLng);
  final double a = (dLat / 2).abs();
  final double b = (dLng / 2).abs();
  final double h =
      (1 - cos(2 * a)) / 2 + cos(rad(fromLat)) * cos(rad(toLat)) * (1 - cos(2 * b)) / 2;
  return 2 * earthKm * asin(h <= 0 ? 0 : (h >= 1 ? 1 : sqrt(h)));
}

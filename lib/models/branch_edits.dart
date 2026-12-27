/// What the gym itself changed about a branch.
///
/// The branch was listed with a name, an address and a phone; these are the
/// values the gym wrote over them, plus the place it set from the map and the
/// machines it says it has. Nothing here is typed as a coordinate: the place
/// comes from one device fix.
class BranchEdits {
  const BranchEdits({
    this.name,
    this.address,
    this.phone,
    this.lat,
    this.lng,
    this.equipment = const <String>[],
  });

  final String? name;
  final String? address;
  final String? phone;
  final double? lat;
  final double? lng;

  /// The machines the gym lists, in the order it added them.
  final List<String> equipment;

  bool get hasPlace => lat != null && lng != null;

  BranchEdits copyWith({
    String? name,
    String? address,
    String? phone,
    double? lat,
    double? lng,
    List<String>? equipment,
  }) =>
      BranchEdits(
        name: name ?? this.name,
        address: address ?? this.address,
        phone: phone ?? this.phone,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        equipment: equipment ?? this.equipment,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (name != null) 'name': name,
        if (address != null) 'address': address,
        if (phone != null) 'phone': phone,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        'equipment': equipment,
      };

  static BranchEdits fromJson(Map<String, dynamic> json) => BranchEdits(
        name: json['name'] is String ? json['name'] as String : null,
        address: json['address'] is String ? json['address'] as String : null,
        phone: json['phone'] is String ? json['phone'] as String : null,
        lat: json['lat'] is num ? (json['lat'] as num).toDouble() : null,
        lng: json['lng'] is num ? (json['lng'] as num).toDouble() : null,
        equipment: json['equipment'] is List
            ? <String>[
                for (final Object? e in json['equipment'] as List)
                  if (e is String && e.trim().isNotEmpty) e,
              ]
            : const <String>[],
      );
}

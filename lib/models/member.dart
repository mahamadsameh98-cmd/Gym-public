/// A person on the customer side of the app.
class Member {
  const Member({
    required this.id,
    required this.name,
    required this.memberCode,
    required this.homeGymId,
    required this.joinedAt,
    this.phone = '',
    this.area = '',
    this.city = '',
    this.visitsThisMonth = 0,
    this.lastVisitAt,
  });

  final String id;
  final String name;

  /// Printed on the member card, e.g. "GR-4821-77".
  final String memberCode;
  final String homeGymId;
  final DateTime joinedAt;
  final String phone;

  /// Where he says he is. Typed by him, stored on his own record, and empty
  /// until he sets it: the app never fills this with a demo neighbourhood.
  final String area;
  final String city;

  final int visitsThisMonth;
  final DateTime? lastVisitAt;

  static Member fromJson(Map<dynamic, dynamic> raw) {
    return Member(
      id: '${raw['id']}',
      name: '${raw['name']}',
      memberCode: '${raw['memberCode']}',
      homeGymId: '${raw['homeGymId'] ?? ''}',
      joinedAt: DateTime.tryParse('${raw['joinedAt']}') ?? DateTime(2026),
      phone: '${raw['phone'] ?? ''}',
      area: '${raw['area'] ?? ''}',
      city: '${raw['city'] ?? ''}',
      visitsThisMonth:
          raw['visitsThisMonth'] is int ? raw['visitsThisMonth'] as int : 0,
      lastVisitAt: raw['lastVisitAt'] is String
          ? DateTime.tryParse(raw['lastVisitAt'] as String)
          : null,
    );
  }

  /// A member with one field changed. Used when the member picks his gym.
  Member copyWith({
    String? homeGymId,
    String? name,
    String? phone,
    String? area,
    String? city,
    String? memberCode,
  }) {
    return Member(
      id: id,
      name: name ?? this.name,
      memberCode: memberCode ?? this.memberCode,
      homeGymId: homeGymId ?? this.homeGymId,
      joinedAt: joinedAt,
      phone: phone ?? this.phone,
      area: area ?? this.area,
      city: city ?? this.city,
      visitsThisMonth: visitsThisMonth,
      lastVisitAt: lastVisitAt,
    );
  }

  /// First name, for greetings.
  String get firstName {
    final List<String> parts = name.trim().split(' ');
    return parts.isEmpty ? name : parts.first;
  }
}

extension MemberJson on Member {
  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'memberCode': memberCode,
        'homeGymId': homeGymId,
        'joinedAt': joinedAt.toIso8601String(),
        'phone': phone,
        'area': area,
        'city': city,
        'visitsThisMonth': visitsThisMonth,
        'lastVisitAt': lastVisitAt?.toIso8601String(),
      };
}

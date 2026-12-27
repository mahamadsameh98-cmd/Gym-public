/// One person walking into the gym, as the Scan tab records him.
///
/// The entry log on Home and the «داخلين النهاردة» card read this same list, so
/// the number and the log can never disagree: there is one record, and both are
/// views of it.
library;

/// Who the code resolved to. Three kinds of person walk through a gym's door.
enum GymEntryKind {
  client('عميل الجيم'),
  trainerClient('عميل مدرب'),
  team('من الفريق');

  const GymEntryKind(this.label);

  final String label;
}

class GymEntry {
  const GymEntry({
    required this.id,
    required this.memberId,
    required this.name,
    required this.at,
    required this.kind,
  });

  final String id;
  final String memberId;
  final String name;
  final DateTime at;
  final GymEntryKind kind;

  bool onDay(DateTime day) =>
      at.year == day.year && at.month == day.month && at.day == day.day;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'memberId': memberId,
        'name': name,
        'at': at.toIso8601String(),
        'kind': kind.name,
      };

  static GymEntry? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }
    final Object? id = json['id'];
    final Object? memberId = json['memberId'];
    final Object? name = json['name'];
    final Object? at = json['at'];
    final Object? kind = json['kind'];
    if (id is! String || memberId is! String || name is! String || at is! String) {
      return null;
    }
    final DateTime? when = DateTime.tryParse(at);
    if (when == null) {
      return null;
    }
    return GymEntry(
      id: id,
      memberId: memberId,
      name: name,
      at: when,
      kind: GymEntryKind.values.firstWhere(
        (GymEntryKind k) => k.name == kind,
        orElse: () => GymEntryKind.client,
      ),
    );
  }
}

/// Money the gym took at the desk for a subscription.
///
/// A collection records who paid, how much, whether it was cash or card, which
/// staff member took it and when. It does NOT change the subscription's own
/// state: the subscription is what the member bought, the collection is the
/// money moving, and mixing the two is how a desk loses track of what it holds.
enum CollectionMethod { cash, card }

extension CollectionMethodLabel on CollectionMethod {
  String get label => this == CollectionMethod.cash ? 'كاش' : 'كارت';
}

class GymCollection {
  const GymCollection({
    required this.id,
    required this.gymId,
    required this.memberId,
    required this.memberName,
    required this.amount,
    required this.method,
    required this.staffName,
    required this.at,
  });

  final String id;
  final String gymId;
  final String memberId;
  final String memberName;

  /// In whole pounds.
  final int amount;
  final CollectionMethod method;

  /// Who took the money. A shift settles against a name, not a till.
  final String staffName;
  final DateTime at;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'memberId': memberId,
        'memberName': memberName,
        'amount': amount,
        'method': method.name,
        'staffName': staffName,
        'at': at.toIso8601String(),
      };

  static GymCollection? fromJson(Map<String, dynamic> json) {
    final Object? id = json['id'];
    final Object? gymId = json['gymId'];
    final Object? amount = json['amount'];
    final Object? at = json['at'];
    if (id is! String || gymId is! String || amount is! int) {
      return null;
    }
    final DateTime? when = at is String ? DateTime.tryParse(at) : null;
    if (when == null) {
      return null;
    }
    return GymCollection(
      id: id,
      gymId: gymId,
      memberId: json['memberId'] is String ? json['memberId'] as String : '',
      memberName:
          json['memberName'] is String ? json['memberName'] as String : '',
      amount: amount,
      method: CollectionMethod.values.firstWhere(
        (CollectionMethod m) => m.name == json['method'],
        orElse: () => CollectionMethod.cash,
      ),
      staffName: json['staffName'] is String ? json['staffName'] as String : '',
      at: when,
    );
  }
}

/// A shift the desk closed: what the staff member declared they hold.
class ShiftSettlement {
  const ShiftSettlement({
    required this.id,
    required this.gymId,
    required this.staffName,
    required this.declaredCash,
    required this.recordedCash,
    required this.at,
  });

  final String id;
  final String gymId;
  final String staffName;

  /// What the staff member says is in the drawer.
  final int declaredCash;

  /// What the app recorded as collected in cash on that shift.
  final int recordedCash;
  final DateTime at;

  /// The difference the owner has to ask about. Zero is a clean shift.
  int get difference => declaredCash - recordedCash;
}

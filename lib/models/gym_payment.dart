/// A gym's payment for its platform subscription.
///
/// Two paths, one record: a manual InstaPay transfer the gym uploads a
/// screenshot for, and later a gateway payment that arrives on its own. The
/// record names the gym, the plan and the amount, so the admin's queue can say
/// who paid what without opening anything else.
enum GymPaymentMethod { instapay, gateway }

enum GymPaymentStatus { waiting, activated, rejected }

extension GymPaymentLabels on GymPaymentStatus {
  String get label {
    switch (this) {
      case GymPaymentStatus.waiting:
        return 'مستنية التفعيل';
      case GymPaymentStatus.activated:
        return 'متفعّلة';
      case GymPaymentStatus.rejected:
        return 'مرفوضة';
    }
  }
}

class GymPayment {
  const GymPayment({
    required this.id,
    required this.gymId,
    required this.gymName,
    required this.months,
    required this.amount,
    required this.submittedAt,
    this.method = GymPaymentMethod.instapay,
    this.status = GymPaymentStatus.waiting,
    this.shot = '',
    this.planLabel = '',
  });

  final String id;
  final String gymId;
  final String gymName;

  /// The duration the gym paid for, in months.
  final int months;

  /// What it paid, in whole pounds.
  final int amount;

  final DateTime submittedAt;
  final GymPaymentMethod method;
  final GymPaymentStatus status;

  /// The transfer screenshot, as stored on the device: base64, already
  /// downscaled. Empty when the gym attached nothing, and the queue says so
  /// rather than showing a blank box that looks like a broken image.
  final String shot;

  /// "سنة" or "3 شهور", when the plan is known.
  final String planLabel;

  GymPayment copyWith({GymPaymentStatus? status}) => GymPayment(
        id: id,
        gymId: gymId,
        gymName: gymName,
        months: months,
        amount: amount,
        submittedAt: submittedAt,
        method: method,
        status: status ?? this.status,
        shot: shot,
        planLabel: planLabel,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'gymName': gymName,
        'months': months,
        'amount': amount,
        'submittedAt': submittedAt.toIso8601String(),
        'method': method.name,
        'status': status.name,
        'shot': shot,
        'planLabel': planLabel,
      };

  static GymPayment? fromJson(Map<String, dynamic> json) {
    final Object? id = json['id'];
    final Object? gymId = json['gymId'];
    final Object? months = json['months'];
    final Object? amount = json['amount'];
    final Object? at = json['submittedAt'];
    if (id is! String || gymId is! String || months is! int || amount is! int) {
      return null;
    }
    final DateTime? submittedAt =
        at is String ? DateTime.tryParse(at) : null;
    if (submittedAt == null) {
      return null;
    }
    return GymPayment(
      id: id,
      gymId: gymId,
      gymName: json['gymName'] is String ? json['gymName'] as String : '',
      months: months,
      amount: amount,
      submittedAt: submittedAt,
      method: GymPaymentMethod.values.firstWhere(
        (GymPaymentMethod m) => m.name == json['method'],
        orElse: () => GymPaymentMethod.instapay,
      ),
      status: GymPaymentStatus.values.firstWhere(
        (GymPaymentStatus s) => s.name == json['status'],
        orElse: () => GymPaymentStatus.waiting,
      ),
      shot: json['shot'] is String ? json['shot'] as String : '',
      planLabel: json['planLabel'] is String ? json['planLabel'] as String : '',
    );
  }
}

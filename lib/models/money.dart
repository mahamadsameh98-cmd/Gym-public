/// The platform's cut and the gateway's fee, and how one charge divides.
///
/// THE RULE, FROM THE USER (settled): when a payment is undone, for a
/// cancellation or for ending a subscription, the platform's commission is
/// never returned, the provider returns the part it received, and the gateway
/// fee was spent when the card was charged and is not recovered. A member who
/// cancels therefore gets back less than they paid, and the payment screen says
/// so before they pay.
///
/// THE COMMISSION, FROM THE USER (settled): the platform owner sets it himself,
/// and it is flexible: a fixed amount in pounds, a percentage, or both added
/// together on the same charge. It applies to every payment that moves through
/// the platform, for a gym, a coach or a nutrition specialist. Zero when the
/// owner sets neither.
///
/// Until he gives a real number, the seed is labelled illustrative wherever it
/// is printed: [PlatformFees.illustrative]. A figure derived from a rate nobody
/// set is never presented as the platform's price.
class PlatformFees {
  const PlatformFees({
    this.commissionFixed = 0,
    this.commissionPercent = 0,
    this.gatewayFeePercent = 2.5,
    this.isConfigured = false,
    this.illustrative = false,
  });

  /// The seed shown until the owner sets his own: five pounds plus ten percent,
  /// labelled as an example rather than a rate.
  static const PlatformFees example = PlatformFees(
    commissionFixed: 5,
    commissionPercent: 10,
    isConfigured: false,
    illustrative: true,
  );

  /// What the owner set, or the illustrative seed when he has set nothing.
  static const PlatformFees standard = example;

  /// The flat part of the platform's cut, in whole pounds.
  final int commissionFixed;

  /// The percentage part of the platform's cut, added to the flat part.
  final double commissionPercent;

  /// What the payment gateway keeps. Not the platform's cut, and not the
  /// owner's to set: it belongs to the gateway.
  final double gatewayFeePercent;

  /// True once the owner saved his own numbers.
  final bool isConfigured;

  /// True while the numbers above are the example, not his.
  final bool illustrative;

  /// True when the owner set neither part, so the platform takes nothing.
  bool get isZero => commissionFixed == 0 && commissionPercent == 0;

  /// The platform's cut on one charge: the flat part plus the percentage part.
  int commissionOn(int amount) =>
      commissionFixed + (amount * commissionPercent / 100).round();

  /// Whether a screen may print a figure from these numbers: only when they are
  /// the owner's, or when the example is printed with its label.
  bool get printable => isConfigured || illustrative;

  PlatformFees copyWith({
    int? commissionFixed,
    double? commissionPercent,
    bool? isConfigured,
    bool? illustrative,
  }) =>
      PlatformFees(
        commissionFixed: commissionFixed ?? this.commissionFixed,
        commissionPercent: commissionPercent ?? this.commissionPercent,
        gatewayFeePercent: gatewayFeePercent,
        isConfigured: isConfigured ?? this.isConfigured,
        illustrative: illustrative ?? this.illustrative,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'commissionFixed': commissionFixed,
        'commissionPercent': commissionPercent,
        'gatewayFeePercent': gatewayFeePercent,
        'isConfigured': isConfigured,
        'illustrative': illustrative,
      };

  static PlatformFees? fromJson(Map<String, dynamic> json) {
    final Object? fixed = json['commissionFixed'];
    final Object? percent = json['commissionPercent'];
    if (fixed is! int || percent is! num) {
      return null;
    }
    return PlatformFees(
      commissionFixed: fixed,
      commissionPercent: percent.toDouble(),
      gatewayFeePercent:
          json['gatewayFeePercent'] is num ? (json['gatewayFeePercent'] as num).toDouble() : 2.5,
      isConfigured: json['isConfigured'] == true,
      illustrative: json['illustrative'] == true,
    );
  }
}

/// One charge, divided: what the platform keeps, what the gateway took, and
/// what the provider actually received.
class MoneySplit {
  const MoneySplit({
    required this.amount,
    required this.commission,
    required this.gatewayFee,
    this.configured = false,
    this.illustrative = false,
  });

  factory MoneySplit.of(int amount,
      {PlatformFees fees = PlatformFees.standard}) {
    final int commission = fees.commissionOn(amount);
    final int gatewayFee = (amount * fees.gatewayFeePercent / 100).round();
    return MoneySplit(
      amount: amount,
      commission: commission,
      gatewayFee: gatewayFee,
      configured: fees.isConfigured,
      illustrative: fees.illustrative && !fees.isConfigured,
    );
  }

  /// What the member paid, in whole pounds.
  final int amount;

  /// The platform's cut. Never returned to the member, in any case.
  final int commission;

  /// The gateway's fee. Spent at the moment of the charge.
  final int gatewayFee;

  /// Whether this split came from numbers the owner actually set.
  final bool configured;

  /// Whether the figures come from the labelled example rather than the owner.
  final bool illustrative;

  /// What the provider received, and the most it can return.
  int get providerShare => amount - commission - gatewayFee;

  /// What the member gets back when the whole sale is undone.
  int get refundedToMember => providerShare;

  /// What the platform keeps when the sale is undone: its commission and the
  /// gateway's fee, both of which are already gone from the member's side.
  int get keptByPlatform => amount - providerShare;

  /// What comes back when only [days] of a [total] run are unused. The
  /// commission and the fee come off the top, so the parts returned are always
  /// smaller than the share they are taken from.
  int refundForUnused(int days, int total) {
    if (total <= 0 || days <= 0) {
      return 0;
    }
    final int unused = days > total ? total : days;
    return (providerShare * unused / total).floor();
  }
}

/// What the platform took against what providers received, across the charges
/// it actually recorded.
class PlatformEarnings {
  const PlatformEarnings({
    required this.charges,
    required this.gross,
    required this.commission,
    required this.gatewayFee,
  });

  static const PlatformEarnings none = PlatformEarnings(
    charges: 0,
    gross: 0,
    commission: 0,
    gatewayFee: 0,
  );

  /// How many charges carried a split.
  final int charges;

  /// What members paid in total.
  final int gross;

  /// The platform's cut in total.
  final int commission;

  /// What the gateway kept in total.
  final int gatewayFee;

  int get providerShare => gross - commission - gatewayFee;
}

import 'money.dart';
import '../util/format.dart';

/// How the member chose to pay for a booking.
enum PaymentMethod { onlineCard, atGym }

extension PaymentMethodInfo on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.onlineCard:
        return 'دفع أونلاين';
      case PaymentMethod.atGym:
        return 'الدفع في الجيم';
    }
  }

  String get note {
    switch (this) {
      case PaymentMethod.onlineCard:
        return 'دفع تجريبي بكارت وهمي، مفيش فلوس بتتحول';
      case PaymentMethod.atGym:
        return 'الكود بيتعمل باسمك وتدفع في الاستقبال';
    }
  }
}

/// Where a booking is in its life.
enum BookingStatus { confirmed, completed, canceled }

extension BookingStatusInfo on BookingStatus {
  String get label {
    switch (this) {
      case BookingStatus.confirmed:
        return 'مؤكد';
      case BookingStatus.completed:
        return 'خلص';
      case BookingStatus.canceled:
        return 'ملغي';
    }
  }

  bool get isPast => this != BookingStatus.confirmed;
}

/// What the screens hand to the data layer to create a booking.
class BookingRequest {
  const BookingRequest({
    required this.gymId,
    required this.branchId,
    required this.planId,
    required this.startDate,
    required this.paymentMethod,
    this.cardLast4 = '',
    this.split,
    this.discountEgp = 0,
    this.couponCode = '',
  });

  final String gymId;
  final String branchId;
  final String planId;
  final DateTime startDate;
  final PaymentMethod paymentMethod;

  /// Last four digits only, and only for display. Nothing else about the card
  /// ever leaves the form.
  final String cardLast4;

  /// The split the gateway produced when the card was charged. Stored, never
  /// recomputed: a rate that changes next month must not rewrite what this
  /// member was charged.
  final MoneySplit? split;

  /// What a gym's own discount code took off the plan price, in EGP. Zero when
  /// no code was used.
  final int discountEgp;

  /// The code that was applied, as it was typed, upper case. Empty when none.
  final String couponCode;
}

/// A booking the member is about to pay for, with every label the payment and
/// review screens print. Built by the booking flow, not by the payment screen,
/// so the payment screen holds no pricing logic.
class BookingDraft {
  const BookingDraft({
    required this.gymId,
    required this.gymName,
    required this.branchId,
    required this.branchName,
    required this.planId,
    required this.planName,
    required this.planPeriod,
    required this.startDate,
    required DateTime endsAt,
    required this.amount,
    this.discountEgp = 0,
    this.couponCode = '',
  }) : _endsAt = endsAt;

  final String gymId;
  final String gymName;
  final String branchId;
  final String branchName;
  final String planId;
  final String planName;
  final String planPeriod;
  final DateTime startDate;

  /// Exclusive end, private on purpose: screens print [endsOn].
  final DateTime _endsAt;
  final int amount;

  /// What the gym's discount code takes off [amount], already validated
  /// against that gym's code. Zero when no code was applied.
  final int discountEgp;

  /// The code behind [discountEgp], upper case, for the record.
  final String couponCode;

  /// What the member actually owes: the plan price less the code.
  int get total => amount - discountEgp;

  /// The last day the member can use.
  DateTime get endsOn => lastUsableDay(_endsAt);

  BookingRequest toRequest({
    required PaymentMethod method,
    String cardLast4 = '',
    MoneySplit? split,
    int? discountEgp,
    String? couponCode,
  }) {
    return BookingRequest(
      gymId: gymId,
      branchId: branchId,
      planId: planId,
      startDate: startDate,
      paymentMethod: method,
      cardLast4: cardLast4,
      split: split,
      discountEgp: discountEgp ?? this.discountEgp,
      couponCode: couponCode ?? this.couponCode,
    );
  }
}

/// A confirmed booking.
class Booking {
  const Booking({
    required this.id,
    required this.code,
    required this.memberId,
    required this.memberName,
    required this.gymId,
    required this.gymName,
    required this.branchId,
    required this.branchName,
    required this.planId,
    required this.planName,
    required this.startDate,
    required DateTime endsAt,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.cardLast4 = '',
    this.split,
    this.discountEgp = 0,
    this.couponCode = '',
  }) : _endsAt = endsAt;

  final String id;

  /// Short code the member shows at reception, e.g. "GR-4821-77".
  final String code;
  final String memberId;
  final String memberName;
  final String gymId;
  final String gymName;
  final String branchId;
  final String branchName;
  final String planId;
  final String planName;
  final DateTime startDate;

  /// Exclusive end, private on purpose: screens print [endsOn].
  final DateTime _endsAt;
  final int amount;

  /// The last day the member can use.
  DateTime get endsOn => lastUsableDay(_endsAt);
  final PaymentMethod paymentMethod;
  final BookingStatus status;
  final DateTime createdAt;
  final String cardLast4;

  /// What a gym's discount code took off this booking, and which code it was.
  /// [amount] is already net of it.
  final int discountEgp;
  final String couponCode;

  /// What was actually taken, as it was taken. Null means nothing was charged
  /// yet (paying at the gym), so there is nothing to give back either.
  final MoneySplit? split;

  /// The money on this booking, for a screen that has to talk about a refund.
  /// A booking with no split falls back to the current rates, which is honest
  /// for a quote and wrong for a receipt - so anything that reports what a
  /// member paid reads [split], not this.
  MoneySplit get money => split ?? MoneySplit.of(amount);

  /// What the QR stands for. A real backend will sign this; the shape is
  /// already the one the reception scanner will read.
  String get qrPayload => 'GYMREACH|$code|$gymId|$branchId';

  bool get isPast => status.isPast;

  int get daysToStart {
    final DateTime today =
        DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    final DateTime start =
        DateTime(startDate.year, startDate.month, startDate.day);
    return start.difference(today).inDays;
  }

  String get paymentLabel => paymentMethod == PaymentMethod.onlineCard
      ? (cardLast4.isEmpty
          ? PaymentMethod.onlineCard.label
          : '${PaymentMethod.onlineCard.label} · كارت $cardLast4')
      : PaymentMethod.atGym.label;
}

/// A day the member can start on, with how many places are left.
class StartDateOption {
  const StartDateOption({required this.date, required this.spotsLeft});

  final DateTime date;
  final int spotsLeft;

  bool get isFull => spotsLeft <= 0;
}

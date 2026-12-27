import '../../models/money.dart';
import 'package:flutter/widgets.dart';

/// The payment seam. The gateway decision is not settled: collecting and
/// paying out money ourselves needs a Central Bank licence, so the likely
/// shape is a split payment where the gateway settles the provider directly
/// and the platform only ever receives its commission.
///
/// Because of that, nothing here holds a provider's balance. There is no
/// payout step and no escrow to write: [PaymentRequest.recipientName] is the
/// party the gateway pays, and the app only records the receipt it gets back.

/// What is being charged, in the app's own terms.
class PaymentRequest {
  const PaymentRequest({
    required this.reference,
    required this.amount,
    required this.description,
    required this.recipientName,
    this.fees = PlatformFees.standard,
  });

  /// The draft or booking this charge belongs to, so a receipt can be matched
  /// back to it.
  final String reference;

  /// Whole Egyptian pounds, the unit the rest of the app shows.
  final int amount;
  final String description;

  /// Who the gateway settles: the coach, the gym, the nutritionist.
  final String recipientName;

  /// The commission the platform owner set when this charge was taken. The
  /// same numbers divide a gym subscription, a coach session and a nutrition
  /// plan, because the fee belongs to the platform, not to the provider type.
  final PlatformFees fees;
}

enum PaymentStatus { paid, declined }

class PaymentReceipt {
  const PaymentReceipt({
    required this.id,
    required this.status,
    required this.amount,
    this.message = '',
    this.split,
    this.simulated = false,
  });

  final String id;
  final PaymentStatus status;
  final int amount;

  /// A decline reason, written for the member.
  final String message;

  /// How the charge divided, recorded at the moment it was taken. Null on a
  /// declined charge: nothing was taken, so there is nothing to divide.
  final MoneySplit? split;

  /// True when the charge behind this receipt moved no money, so nothing may
  /// read it as a payment: not a booking status, not a cashier's till.
  final bool simulated;

  bool get succeeded => status == PaymentStatus.paid;
}

/// The seam, named in one place.
///
/// Nothing else in the app may assume which gateway is behind [PaymentService].
/// Today it is the mock below and no money moves: every receipt it returns is
/// marked simulated, and a simulated receipt must never produce a state that
/// reads as paid. Replacing this seam with a real gateway is the only change
/// the rest of the app should need.
const String kPaymentSeam = 'mock';

abstract class PaymentService {
  /// True when this service moves no money. The app uses it to label a receipt
  /// as a trial and to keep a booking unpaid, rather than trusting that the
  /// only implementation happens to be the mock one.
  bool get simulated;

  /// Charges the member once. Idempotent per [PaymentRequest.reference]: the
  /// same reference must not be charged twice.
  Future<PaymentReceipt> charge(PaymentRequest request);
}

/// Resolves immediately, so the whole flow can be walked and tested without a
/// gateway. It records nothing and moves no money.
class MockPaymentService implements PaymentService {
  @override
  bool get simulated => true;

  MockPaymentService({this.latency = const Duration(milliseconds: 700)});

  final Duration latency;
  final Set<String> _charged = <String>{};
  int _sequence = 0;

  @override
  Future<PaymentReceipt> charge(PaymentRequest request) async {
    await Future<void>.delayed(latency);
    if (_charged.contains(request.reference)) {
      return PaymentReceipt(
      simulated: true,
        id: 'MOCK-${request.reference}',
        status: PaymentStatus.declined,
        amount: request.amount,
        message: 'الدفع ده اتعمل خلاص.',
      );
    }
    _charged.add(request.reference);
    _sequence++;
    return PaymentReceipt(
      simulated: true,
      id: 'MOCK-PAY-$_sequence',
      status: PaymentStatus.paid,
      amount: request.amount,
      split: MoneySplit.of(request.amount, fees: request.fees),
    );
  }
}

/// Makes the payment service reachable the same way auth and sync are.
class PaymentScope extends InheritedWidget {
  const PaymentScope({
    super.key,
    required this.payments,
    required super.child,
  });

  final PaymentService payments;

  static PaymentService of(BuildContext context) {
    final PaymentScope? scope =
        context.dependOnInheritedWidgetOfExactType<PaymentScope>();
    assert(scope != null, 'No PaymentScope above this widget.');
    return scope!.payments;
  }

  @override
  bool updateShouldNotify(PaymentScope oldWidget) =>
      oldWidget.payments != payments;
}

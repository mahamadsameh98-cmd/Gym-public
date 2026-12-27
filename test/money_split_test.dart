import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/money.dart';

void main() {
  test('the commission and the gateway fee never come back to the member', () {
    const int amount = 2000;
    final MoneySplit split = MoneySplit.of(amount);
    expect(split.commission, greaterThan(0));
    expect(split.gatewayFee, greaterThan(0));
    expect(split.refundedToMember, lessThan(amount));
    expect(split.refundedToMember, split.providerShare);
    expect(split.keptByPlatform, split.commission + split.gatewayFee);
  });

  test('ending part way through returns only the unused part of the share', () {
    final MoneySplit split = MoneySplit.of(1200);
    final int whole = split.refundForUnused(30, 30);
    final int half = split.refundForUnused(15, 30);
    expect(whole, split.providerShare);
    expect(half, lessThan(whole));
    expect(split.refundForUnused(0, 30), 0);
    expect(split.refundForUnused(45, 30), split.providerShare);
  });

  test('a paid booking keeps the split it was charged with, not today\'s rates',
      () {
    final MoneySplit charged = MoneySplit.of(2000);
    final Booking booking = Booking(
      id: 'BK-1',
      code: 'GR-1-01',
      memberId: 'm-1',
      memberName: 'محمد',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      branchId: 'b-1',
      branchName: 'فرع الزمالك',
      planId: 'm',
      planName: 'شهري',
      startDate: DateTime(2026, 12, 11),
      endsAt: DateTime(2027, 1, 10),
      amount: 2000,
      paymentMethod: PaymentMethod.onlineCard,
      status: BookingStatus.confirmed,
      createdAt: DateTime(2026, 12, 11),
      split: charged,
    );
    expect(booking.money.refundedToMember, charged.refundedToMember);
    expect(booking.money.commission, charged.commission);
  });

  test('a booking paid at the gym carries no split, because nothing was taken',
      () {
    final Booking booking = Booking(
      id: 'BK-2',
      code: 'GR-2-01',
      memberId: 'm-1',
      memberName: 'محمد',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      branchId: 'b-1',
      branchName: 'فرع الزمالك',
      planId: 'm',
      planName: 'شهري',
      startDate: DateTime(2026, 12, 11),
      endsAt: DateTime(2027, 1, 10),
      amount: 2000,
      paymentMethod: PaymentMethod.atGym,
      status: BookingStatus.confirmed,
      createdAt: DateTime(2026, 12, 11),
    );
    expect(booking.split, isNull);
  });
}

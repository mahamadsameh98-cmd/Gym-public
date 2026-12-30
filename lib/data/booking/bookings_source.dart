import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/booking.dart';

/// Where a member's bookings live.
///
/// A booking is the one record a member makes that another person acts on: he
/// pays, and a person at a desk lets him in. Kept on the device it survives
/// nothing — not a reinstall, not a second phone, and not the gym's own screen.
/// So the member's bookings are written to `bookings/{bookingId}` and read back
/// from it, and the device copy stops being the record.
abstract class BookingsSource {
  Future<Booking> create(Booking booking);

  Future<List<Booking>> forMember(String memberId);

  /// Every booking at one gym.
  ///
  /// The gym's own screen reads this: the rule lets a gym read a booking that
  /// names it, so the query carries the gym id and the server decides each row.
  /// A booking kept only on the member's phone is a booking the desk cannot
  /// see, which is the whole reason this exists.
  Future<List<Booking>> forGym(String gymId);

  Future<Booking> cancel(Booking booking);
}

class FirestoreBookingsSource implements BookingsSource {
  FirestoreBookingsSource({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  static BookingsSource? tryForApp() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirestoreBookingsSource();
  }

  final FirebaseFirestore _db;

  static const String collection = 'bookings';

  @override
  Future<Booking> create(Booking booking) async {
    await _db
        .collection(collection)
        .doc(booking.id)
        .set(bookingToMap(booking));
    return booking;
  }

  @override
  Future<List<Booking>> forMember(String memberId) async {
    // The filter is the rule: `bookings` is readable by its own member, and a
    // query without this equality is refused rather than filtered.
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(collection)
        .where('memberId', isEqualTo: memberId)
        .get();
    final List<Booking> rows = <Booking>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        if (bookingFrom(doc.id, doc.data()) case final Booking b) b,
    ];
    rows.sort((Booking a, Booking b) => b.startDate.compareTo(a.startDate));
    return rows;
  }

  @override
  Future<Booking> cancel(Booking booking) async {
    final Booking canceled = copyBookingWith(
      booking,
      status: BookingStatus.canceled,
    );
    // Only the status moves. The rules let the member change nothing else on a
    // booking he made, and this is the one field they let him write.
    await _db
        .collection(collection)
        .doc(booking.id)
        .update(<String, dynamic>{'status': canceled.status.name});
    return canceled;
  }

  @override
  Future<List<Booking>> forGym(String gymId) async {
    // Filtered by the gym the document names, which is what the rule reads: a
    // query for every booking in the collection is refused rather than
    // filtered.
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(collection)
        .where('gymId', isEqualTo: gymId)
        .get();
    final List<Booking> rows = <Booking>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        if (bookingFrom(doc.id, doc.data()) case final Booking b) b,
    ];
    rows.sort((Booking a, Booking b) => b.startDate.compareTo(a.startDate));
    return rows;
  }
}

/// A booking as a document. Dates are stored as timestamps so a query can order
/// by them; nothing here is a string a human has to parse.
Map<String, dynamic> bookingToMap(Booking booking) => <String, dynamic>{
      'id': booking.id,
      'code': booking.code,
      'memberId': booking.memberId,
      'memberName': booking.memberName,
      'gymId': booking.gymId,
      'gymName': booking.gymName,
      'branchId': booking.branchId,
      'branchName': booking.branchName,
      'planId': booking.planId,
      'planName': booking.planName,
      'startDate': Timestamp.fromDate(booking.startDate),
      'endsAt': Timestamp.fromDate(booking.endsOn.add(const Duration(days: 1))),
      'amount': booking.amount,
      'paymentMethod': booking.paymentMethod.name,
      'status': booking.status.name,
      'createdAt': Timestamp.fromDate(booking.createdAt),
      'cardLast4': booking.cardLast4,
      'discountEgp': booking.discountEgp,
      'couponCode': booking.couponCode,
    };

/// A document as a booking. A row missing what a card needs is skipped rather
/// than drawn half empty.
Booking? bookingFrom(String id, Map<String, dynamic> data) {
  final String code = (data['code'] as String? ?? '').trim();
  final String memberId = (data['memberId'] as String? ?? '').trim();
  if (code.isEmpty || memberId.isEmpty) {
    return null;
  }
  final DateTime? start = _date(data['startDate']);
  final DateTime? end = _date(data['endsAt']);
  if (start == null || end == null) {
    return null;
  }
  return Booking(
    id: (data['id'] as String? ?? id),
    code: code,
    memberId: memberId,
    memberName: (data['memberName'] as String? ?? '').trim(),
    gymId: (data['gymId'] as String? ?? '').trim(),
    gymName: (data['gymName'] as String? ?? '').trim(),
    branchId: (data['branchId'] as String? ?? '').trim(),
    branchName: (data['branchName'] as String? ?? '').trim(),
    planId: (data['planId'] as String? ?? '').trim(),
    planName: (data['planName'] as String? ?? '').trim(),
    startDate: start,
    endsAt: end,
    amount: (data['amount'] is num) ? (data['amount'] as num).round() : 0,
    paymentMethod: PaymentMethod.values.firstWhere(
      (PaymentMethod m) => m.name == data['paymentMethod'],
      orElse: () => PaymentMethod.atGym,
    ),
    status: BookingStatus.values.firstWhere(
      (BookingStatus s) => s.name == data['status'],
      orElse: () => BookingStatus.confirmed,
    ),
    createdAt: _date(data['createdAt']) ?? start,
    cardLast4: (data['cardLast4'] as String? ?? '').trim(),
    discountEgp:
        (data['discountEgp'] is num) ? (data['discountEgp'] as num).round() : 0,
    couponCode: (data['couponCode'] as String? ?? '').trim(),
  );
}

DateTime? _date(Object? value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  if (value is String) {
    return DateTime.tryParse(value);
  }
  return null;
}

/// A booking with one field moved, for the cancel path: the row is copied, not
/// mutated, so nothing that already holds it sees a booking change underneath.
Booking copyBookingWith(Booking b, {required BookingStatus status}) => Booking(
      id: b.id,
      code: b.code,
      memberId: b.memberId,
      memberName: b.memberName,
      gymId: b.gymId,
      gymName: b.gymName,
      branchId: b.branchId,
      branchName: b.branchName,
      planId: b.planId,
      planName: b.planName,
      startDate: b.startDate,
      endsAt: b.endsOn.add(const Duration(days: 1)),
      amount: b.amount,
      paymentMethod: b.paymentMethod,
      status: status,
      createdAt: b.createdAt,
      cardLast4: b.cardLast4,
      discountEgp: b.discountEgp,
      couponCode: b.couponCode,
      split: b.split,
    );

/// A source a test can hand in: rows in memory, no database.
class MemoryBookingsSource implements BookingsSource {
  MemoryBookingsSource([List<Booking>? initial])
      : rows = <Booking>[...?initial];

  final List<Booking> rows;

  @override
  Future<Booking> create(Booking booking) async {
    rows.removeWhere((Booking b) => b.id == booking.id);
    rows.add(booking);
    return booking;
  }

  @override
  Future<List<Booking>> forMember(String memberId) async {
    final List<Booking> mine =
        rows.where((Booking b) => b.memberId == memberId).toList();
    mine.sort((Booking a, Booking b) => b.startDate.compareTo(a.startDate));
    return mine;
  }

  @override
  Future<List<Booking>> forGym(String gymId) async {
    final List<Booking> atGym =
        rows.where((Booking b) => b.gymId == gymId).toList();
    atGym.sort((Booking a, Booking b) => b.startDate.compareTo(a.startDate));
    return atGym;
  }

  @override
  Future<Booking> cancel(Booking booking) async {
    final int index = rows.indexWhere((Booking b) => b.id == booking.id);
    if (index < 0) {
      throw StateError('Unknown booking ${booking.id}');
    }
    final Booking canceled =
        copyBookingWith(rows[index], status: BookingStatus.canceled);
    rows[index] = canceled;
    return canceled;
  }
}

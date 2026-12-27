// The member's own records, as the database holds them: what he is subscribed
// to, the visits the gym recorded, and the bookings he made.
//
// These three are the only things in the app that must survive a reinstall and
// be readable from a second device, because they are the thing he paid for. The
// device store cannot do that: it dies with the app's data.
//
// One membership per member, keyed by his uid, so the rules never have to trust
// a query filter to keep one member's record away from another's. A membership
// is written by the gym, at the gym, when he pays there: the member cannot
// grant himself one, and the rules refuse it.

import 'package:cloud_firestore/cloud_firestore.dart';

/// Collection names, in one place so the rules, the tests and the app agree.
class LedgerCollections {
  static const String memberships = 'memberships';
  static const String visits = 'visits';
  static const String bookings = 'bookings';
}

/// What a member is subscribed to at one gym, and until when.
class MembershipRecord {
  const MembershipRecord({
    required this.memberId,
    required this.gymId,
    required this.gymName,
    required this.planName,
    required this.status,
    required this.startedAt,
    required this.endsAt,
    required this.priceEgp,
    this.memberName = '',
  });

  final String memberId;
  final String gymId;
  final String gymName;
  final String planName;

  /// The word the gym uses for it: «شغال», «خلص», «موقوف».
  final String status;
  final DateTime startedAt;
  final DateTime endsAt;
  final int priceEgp;

  /// The name the member gave the gym when he accepted the scan. A member list
  /// of uids is not a member list.
  final String memberName;

  bool get active =>
      status == 'شغال' && endsAt.isAfter(DateTime.now().toUtc());

  int get daysLeft {
    final int days = endsAt.difference(DateTime.now().toUtc()).inDays;
    return days < 0 ? 0 : days;
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'memberId': memberId,
        'gymId': gymId,
        'gymName': gymName,
        'planName': planName,
        'status': status,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'endsAt': endsAt.toUtc().toIso8601String(),
        'priceEgp': priceEgp,
        'memberName': memberName,
      };

  static MembershipRecord? fromMap(Map<String, dynamic> m) {
    final Object? memberId = m['memberId'];
    final Object? gymId = m['gymId'];
    if (memberId is! String || gymId is! String) {
      return null;
    }
    return MembershipRecord(
      memberId: memberId,
      gymId: gymId,
      gymName: m['gymName'] is String ? m['gymName'] as String : '',
      planName: m['planName'] is String ? m['planName'] as String : '',
      status: m['status'] is String ? m['status'] as String : '',
      startedAt: _date(m['startedAt']),
      endsAt: _date(m['endsAt']),
      priceEgp: m['priceEgp'] is num ? (m['priceEgp'] as num).toInt() : 0,
      memberName: m['memberName'] is String ? m['memberName'] as String : '',
    );
  }
}

/// One time a member came in. The gym records it; the member reads it.
class VisitRecord {
  const VisitRecord({
    required this.id,
    required this.memberId,
    required this.gymId,
    required this.at,
    required this.minutes,
  });

  final String id;
  final String memberId;
  final String gymId;
  final DateTime at;
  final int minutes;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'memberId': memberId,
        'gymId': gymId,
        'at': at.toUtc().toIso8601String(),
        'minutes': minutes,
      };

  static VisitRecord? fromMap(String id, Map<String, dynamic> m) {
    final Object? memberId = m['memberId'];
    final Object? gymId = m['gymId'];
    if (memberId is! String || gymId is! String) {
      return null;
    }
    return VisitRecord(
      id: id,
      memberId: memberId,
      gymId: gymId,
      at: _date(m['at']),
      minutes: m['minutes'] is num ? (m['minutes'] as num).toInt() : 0,
    );
  }
}

/// One booking a member made for himself.
class BookingRecord {
  const BookingRecord({
    required this.id,
    required this.memberId,
    required this.gymId,
    required this.slot,
    required this.status,
    required this.at,
  });

  final String id;
  final String memberId;
  final String gymId;

  /// The slot as the member reads it: «السبت 19 ديسمبر · 6:00 م».
  final String slot;
  final String status;
  final DateTime at;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'memberId': memberId,
        'gymId': gymId,
        'slot': slot,
        'status': status,
        'at': at.toUtc().toIso8601String(),
      };

  static BookingRecord? fromMap(String id, Map<String, dynamic> m) {
    final Object? memberId = m['memberId'];
    final Object? gymId = m['gymId'];
    if (memberId is! String || gymId is! String) {
      return null;
    }
    return BookingRecord(
      id: id,
      memberId: memberId,
      gymId: gymId,
      slot: m['slot'] is String ? m['slot'] as String : '',
      status: m['status'] is String ? m['status'] as String : '',
      at: _date(m['at']),
    );
  }
}

DateTime _date(Object? v) {
  if (v is String) {
    return DateTime.tryParse(v)?.toUtc() ??
        DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  if (v is Timestamp) {
    return v.toDate().toUtc();
  }
  return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
}

/// What a screen needs from the ledger, so a test can hand in a fake.
abstract class MemberLedgerApi {
  Future<void> openMembership(MembershipRecord record);
  Future<String> recordVisit(VisitRecord visit);
  Future<String> book(BookingRecord booking);
  Future<MembershipRecord?> membership(String memberId);
  Future<List<MembershipRecord>> membershipsAtGym(String gymId);
  Future<List<VisitRecord>> visitsAtGym(String gymId, {int limit = 50});
  Future<List<VisitRecord>> visitsForMember(String memberId, {int limit = 50});
}

class MemberLedgerRepository implements MemberLedgerApi {
  MemberLedgerRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// The repository when Firebase is up, null when it is not.
  ///
  /// A screen that builds during app start must not throw because Firebase has
  /// not been initialised: the card then shows only what the device knows, and
  /// the reason is the absence of a database rather than a broken screen.
  static MemberLedgerApi? tryForApp() {
    try {
      return MemberLedgerRepository();
    } catch (_) {
      return null;
    }
  }

  final FirebaseFirestore _db;

  /// The gym opens a membership for a member at its own gym. The rules check
  /// that the caller owns that gym, so this cannot be called by the member
  /// himself, and the document names the member it belongs to.
  Future<void> openMembership(MembershipRecord record) async {
    await _db
        .collection(LedgerCollections.memberships)
        .doc(record.memberId)
        .set(record.toMap(), SetOptions(merge: true));
  }

  /// The gym records a visit for a member it has a membership with. The rules
  /// refuse a visit for a stranger.
  Future<String> recordVisit(VisitRecord visit) async {
    final DocumentReference<Map<String, dynamic>> ref = await _db
        .collection(LedgerCollections.visits)
        .add(visit.toMap());
    return ref.id;
  }

  /// A member books a slot for himself.
  Future<String> book(BookingRecord booking) async {
    final DocumentReference<Map<String, dynamic>> ref = await _db
        .collection(LedgerCollections.bookings)
        .add(booking.toMap());
    return ref.id;
  }

  /// The member's membership, read by his own id. Null when he has none.
  Future<MembershipRecord?> membership(String memberId) async {
    if (memberId.isEmpty) {
      return null;
    }
    final DocumentSnapshot<Map<String, dynamic>> doc = await _db
        .collection(LedgerCollections.memberships)
        .doc(memberId)
        .get();
    final Map<String, dynamic>? m = doc.data();
    return m == null ? null : MembershipRecord.fromMap(m);
  }

  /// The visits at one gym that the member made, newest first. The gym id is
  /// part of the query because the rules allow it per gym: a member cannot
  /// list every visit in the database.
  Future<List<VisitRecord>> visits({
    required String memberId,
    required String gymId,
    int limit = 50,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(LedgerCollections.visits)
        .where('memberId', isEqualTo: memberId)
        .where('gymId', isEqualTo: gymId)
        .orderBy('at', descending: true)
        .limit(limit)
        .get();
    return <VisitRecord>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (VisitRecord.fromMap(d.id, d.data()) case final VisitRecord v) v,
    ];
  }

  /// The members of one gym, as its owner reads them. The rules allow this
  /// because each document names the gym and the caller owns it.
  Future<List<MembershipRecord>> membershipsAtGym(String gymId) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(LedgerCollections.memberships)
        .where('gymId', isEqualTo: gymId)
        .get();
    final List<MembershipRecord> rows = <MembershipRecord>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (MembershipRecord.fromMap(d.data()) case final MembershipRecord m) m,
    ];
    rows.sort((MembershipRecord a, MembershipRecord b) =>
        b.startedAt.compareTo(a.startedAt));
    return rows;
  }

  /// The visits recorded at one gym, newest first.
  Future<List<VisitRecord>> visitsAtGym(String gymId, {int limit = 50}) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(LedgerCollections.visits)
        .where('gymId', isEqualTo: gymId)
        .orderBy('at', descending: true)
        .limit(limit)
        .get();
    return <VisitRecord>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (VisitRecord.fromMap(d.id, d.data()) case final VisitRecord v) v,
    ];
  }

  /// The member's own visits, newest first. The query filters on his own uid,
  /// which is the condition the rules check per document.
  Future<List<VisitRecord>> visitsForMember(String memberId,
      {int limit = 50}) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(LedgerCollections.visits)
        .where('memberId', isEqualTo: memberId)
        .orderBy('at', descending: true)
        .limit(limit)
        .get();
    return <VisitRecord>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (VisitRecord.fromMap(d.id, d.data()) case final VisitRecord v) v,
    ];
  }

  /// The member's own bookings at one gym, newest first.
  Future<List<BookingRecord>> bookings({
    required String memberId,
    required String gymId,
    int limit = 50,
  }) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(LedgerCollections.bookings)
        .where('memberId', isEqualTo: memberId)
        .where('gymId', isEqualTo: gymId)
        .orderBy('at', descending: true)
        .limit(limit)
        .get();
    return <BookingRecord>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (BookingRecord.fromMap(d.id, d.data()) case final BookingRecord b) b,
    ];
  }
}

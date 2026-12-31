// The member's own subscriptions, in the database instead of on the phone.
//
// A purchase that vanishes when the app is closed is the worst kind of fault,
// because the member has nothing to show for his money. The device store dies
// with the app's data and knows nothing about a second phone; this one writes
// each period under the member's own uid, so it comes back on a restart and on
// another device.
//
// Where it sits: `memberships/<uid>` is the membership the gym opens when he
// pays at the desk, and only the gym may write it. The periods the member buys
// himself live under `memberships/<uid>/periods/<id>`, which is his own to
// write: the rules allow a member to create a period whose `memberId` is his
// own uid, and nothing else.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/member_subscription.dart';
import '../subscription_store.dart';
import '../firebase/bounded_read.dart';

class FirestoreSubscriptionStore implements SubscriptionStore {
  FirestoreSubscriptionStore({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// The store when Firebase is up, null when it is not, so a build with no
  /// project keeps working on the device store.
  static SubscriptionStore? tryForApp() {
    try {
      return FirestoreSubscriptionStore();
    } catch (_) {
      return null;
    }
  }

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// The account these periods belong to. The app's own member id is not the
  /// account id, and the rules key the path by the account, so this is the
  /// document the store reads and writes.
  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? _periods(String memberId) {
    final String? uid = _uid;
    if (uid == null || uid.isEmpty) {
      return null;
    }
    return _db
        .collection('memberships')
        .doc(uid)
        .collection('periods');
  }

  @override
  Future<List<MemberSubscription>> read(String memberId) async {
    if (memberId.isEmpty) {
      return <MemberSubscription>[];
    }
    final CollectionReference<Map<String, dynamic>>? col = _periods(memberId);
    if (col == null) {
      return <MemberSubscription>[];
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await col.get().bounded();
    final List<MemberSubscription> out = <MemberSubscription>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        if (MemberSubscription.fromJson(doc.data()) != null)
          MemberSubscription.fromJson(doc.data())!,
    ];
    out.sort((MemberSubscription a, MemberSubscription b) =>
        a.startedAt.compareTo(b.startedAt));
    return out;
  }

  @override
  Future<void> write(List<MemberSubscription> rows) async {
    for (final MemberSubscription row in rows) {
      await add(row);
    }
  }

  /// One period, written once. The document id is derived from the period
  /// itself, so writing the same purchase twice — a double tap, a retry after a
  /// dropped connection — updates one document instead of buying it twice.
  @override
  Future<void> add(MemberSubscription row) async {
    final CollectionReference<Map<String, dynamic>>? col = _periods(row.memberId);
    if (col == null) {
      // Nobody signed in: there is no account to file this under, and writing
      // it somewhere else would be inventing one.
      return;
    }
    await col.doc(periodIdFor(row)).set(row.toJson(), SetOptions(merge: true));
  }

  @override
  Future<void> cancelNewest(String memberId, String gymId, DateTime at) async {
    final List<MemberSubscription> rows = await read(memberId);
    for (int i = rows.length - 1; i >= 0; i--) {
      final MemberSubscription row = rows[i];
      if (row.gymId != gymId || row.canceled) {
        continue;
      }
      final MemberSubscription ended = MemberSubscription(
        memberId: row.memberId,
        gymId: row.gymId,
        gymName: row.gymName,
        startedAt: row.startedAt,
        endsAt: row.endsAt,
        canceledAt: at,
      );
      final CollectionReference<Map<String, dynamic>>? col = _periods(memberId);
      if (col == null) {
        return;
      }
      await col.doc(periodIdFor(row)).set(ended.toJson(), SetOptions(merge: true));
      return;
    }
  }

  /// A stable id for a period: the gym and the day it started. Two periods at
  /// the same gym starting on the same day are the same period.
  static String periodIdFor(MemberSubscription row) {
    final String day = row.startedAt.toUtc().toIso8601String().substring(0, 10);
    return '${row.gymId}_$day';
  }
}

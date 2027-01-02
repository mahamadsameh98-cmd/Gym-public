import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/membership.dart';
import 'firebase/bounded_read.dart';

/// The member's membership, read from the platform's documents.
///
/// `memberships/<uid>` is the membership the gym opens when he pays at the
/// desk, and only the gym may write it: the rules check that the caller owns
/// the gym the document names, so a member cannot grant himself one. This is
/// the read half, and it is what makes the card say the same thing on his
/// phone and on a second one.
///
/// The document is:
///   memberId, gymId, planId, planName, status,
///   startedAt, endsAt (ISO strings), visits, paid,
///   hold: {frozenAt, remainingDays, days} when a pause is running.
///
/// A membership that is not there answers null, and the screen keeps whatever
/// it showed before: no membership is a real answer, not an error.
class FirestoreMembershipReader {
  FirestoreMembershipReader({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// Null when there is no project, which is what a build without Firebase
  /// hands back: the phone's own copy is the whole record then, as before.
  static FirestoreMembershipReader? tryForApp() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirestoreMembershipReader();
  }

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Future<Membership?> load([String? uid]) async {
    final String who = uid ?? _auth.currentUser?.uid ?? '';
    if (who.isEmpty) {
      return null;
    }
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _db.collection('memberships').doc(who).get().bounded();
    final Map<String, dynamic>? data = doc.data();
    if (data == null) {
      return null;
    }
    return fromDoc(who, data);
  }

  static Membership? fromDoc(String uid, Map<String, dynamic> data) {
    final DateTime? started =
        DateTime.tryParse(data['startedAt'] is String ? data['startedAt'] as String : '');
    final DateTime? ends =
        DateTime.tryParse(data['endsAt'] is String ? data['endsAt'] as String : '');
    final String gymId = data['gymId'] is String ? data['gymId'] as String : '';
    if (started == null || ends == null || gymId.isEmpty) {
      return null;
    }
    MembershipHold? hold;
    final Object? rawHold = data['hold'];
    if (rawHold is Map<String, dynamic>) {
      final DateTime? frozen = DateTime.tryParse(
          rawHold['frozenAt'] is String ? rawHold['frozenAt'] as String : '');
      if (frozen != null) {
        hold = MembershipHold(
          frozenAt: frozen,
          remainingDays: rawHold['remainingDays'] is num
              ? (rawHold['remainingDays'] as num).toInt()
              : 0,
          days: rawHold['days'] is num ? (rawHold['days'] as num).toInt() : 0,
        );
      }
    }
    return Membership(
      id: data['planId'] is String ? data['planId'] as String : gymId,
      memberId: data['memberId'] is String ? data['memberId'] as String : uid,
      gymId: gymId,
      planId: data['planId'] is String ? data['planId'] as String : '',
      planName: data['planName'] is String ? data['planName'] as String : '',
      status: _status(data['status']),
      startedAt: started.toLocal(),
      endsAt: ends.toLocal(),
      visits: data['visits'] is num ? (data['visits'] as num).toInt() : 0,
      paid: data['paid'] is num ? (data['paid'] as num).toInt() : 0,
      hold: hold,
    );
  }

  static MembershipStatus _status(Object? raw) {
    final String name = raw is String ? raw : '';
    for (final MembershipStatus s in MembershipStatus.values) {
      if (s.name == name) {
        return s;
      }
    }
    // No status written yet is a membership that exists: the dates decide
    // whether it is still running, which is what the card reads anyway.
    return MembershipStatus.active;
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/visit.dart';
import '../firebase/bounded_read.dart';
import 'gym_visit_store.dart';

/// A member's visits, in the database instead of on the phone.
///
/// The phone store dies with the app's data and knows nothing about a second
/// phone: a visit recorded at the desk is gone when he reinstalls. This writes
/// each visit under its own document, with the member's account id on it, so
/// the gym that recorded it and the member it belongs to both read the same
/// record from anywhere.
///
/// The document carries `memberId` as the account id, which is what the rules
/// compare against: a member reads the visits that name him, the gym reads the
/// visits at its own gym, and nobody reads anybody else's.
class FirestoreGymVisitStore implements GymVisitStore {
  FirestoreGymVisitStore({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// The store when there is a project to write to, null when there is not, so
  /// a build with no Firebase keeps the device store it had.
  static GymVisitStore? tryForApp() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirestoreGymVisitStore();
  }

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static const String collection = 'visits';

  String get _uid => _auth.currentUser?.uid ?? '';

  @override
  Future<void> record(Visit visit) async {
    final String uid = _uid;
    if (uid.isEmpty) {
      return;
    }
    // The member is the caller: a visit filed under somebody else's account is
    // the one thing this must never write, and the rules refuse it anyway.
    final String memberId = visit.memberId.isEmpty ? uid : visit.memberId;
    if (memberId != uid) {
      return;
    }
    await _db.collection(collection).doc(visit.id).set(<String, dynamic>{
      'memberId': memberId,
      'gymId': visit.gymId,
      'gymName': visit.gymName,
      'startedAt': visit.startedAt.toUtc().toIso8601String(),
      'minutes': visit.minutes,
      if (visit.rating != null) 'rating': visit.rating,
      if (visit.note.isNotEmpty) 'note': visit.note,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<List<Visit>> all(String memberId) async {
    final String uid = _uid;
    if (uid.isEmpty || memberId != uid) {
      return <Visit>[];
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(collection)
        .where('memberId', isEqualTo: uid)
        .orderBy('startedAt', descending: true)
        .get()
        .bounded();
    return <Visit>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        if (_visitFrom(doc.id, doc.data()) != null) _visitFrom(doc.id, doc.data())!,
    ];
  }

  @override
  Future<Visit?> last(String memberId) async {
    final List<Visit> visits = await all(memberId);
    return visits.isEmpty ? null : visits.first;
  }

  static Visit? _visitFrom(String id, Map<String, dynamic> data) {
    final DateTime? started = DateTime.tryParse(
        data['startedAt'] is String ? data['startedAt'] as String : '');
    if (started == null) {
      return null;
    }
    return Visit(
      id: id,
      memberId: data['memberId'] is String ? data['memberId'] as String : '',
      gymId: data['gymId'] is String ? data['gymId'] as String : '',
      gymName: data['gymName'] is String ? data['gymName'] as String : '',
      startedAt: started.toLocal(),
      minutes: data['minutes'] is num ? (data['minutes'] as num).toInt() : 0,
      rating: data['rating'] is num ? (data['rating'] as num).toInt() : null,
      note: data['note'] is String ? data['note'] as String : '',
    );
  }
}

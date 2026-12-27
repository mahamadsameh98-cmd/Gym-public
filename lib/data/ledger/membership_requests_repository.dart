// What a member asks a gym for, before the gym has his money.
//
// He pays the gym at the desk, so the app does not sell him a membership: he
// asks, the gym sees the request, and the gym opens the membership when he has
// paid. One record, written by the gym and read by both sides — the member's
// own card shows the membership the gym wrote, and until then it shows the
// request and says the gym has not opened it yet.
//
// A request is the member's to create and the gym's to answer. Neither side can
// write the other's half: the rules check that the memberId is the caller on a
// create, and that the caller owns the gym on an update.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MembershipRequestRecord {
  const MembershipRequestRecord({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.gymId,
    required this.gymName,
    required this.planName,
    required this.createdAt,
    this.status = 'مستني',
  });

  final String id;
  final String memberId;
  final String memberName;
  final String gymId;
  final String gymName;
  final String planName;
  final DateTime createdAt;

  /// «مستني» until the gym answers, then «اتفتح» or «مرفوض».
  final String status;

  bool get pending => status == 'مستني';

  Map<String, dynamic> toMap() => <String, dynamic>{
        'memberId': memberId,
        'memberName': memberName,
        'gymId': gymId,
        'gymName': gymName,
        'planName': planName,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'status': status,
      };

  static MembershipRequestRecord? fromMap(String id, Map<String, dynamic> m) {
    final Object? memberId = m['memberId'];
    final Object? gymId = m['gymId'];
    if (memberId is! String || gymId is! String) {
      return null;
    }
    final Object? created = m['createdAt'];
    return MembershipRequestRecord(
      id: id,
      memberId: memberId,
      memberName: m['memberName'] is String ? m['memberName'] as String : '',
      gymId: gymId,
      gymName: m['gymName'] is String ? m['gymName'] as String : '',
      planName: m['planName'] is String ? m['planName'] as String : '',
      createdAt: created is String
          ? (DateTime.tryParse(created) ?? DateTime.now().toUtc())
          : DateTime.now().toUtc(),
      status: m['status'] is String ? m['status'] as String : 'مستني',
    );
  }
}

abstract class MembershipRequestsApi {
  /// The member asks to join. The record carries his uid, so the gym knows who
  /// is standing at the desk.
  Future<void> request(MembershipRequestRecord request);

  /// The requests waiting at one gym, newest first.
  Future<List<MembershipRequestRecord>> pendingAtGym(String gymId);

  /// The member's own newest request, so his card can say it is waiting.
  Future<MembershipRequestRecord?> newestForMember(String memberId);

  /// The gym answered: the membership was opened, or the request refused.
  Future<void> answer(String requestId, {required String status});
}

class MembershipRequestsRepository implements MembershipRequestsApi {
  MembershipRequestsRepository({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static MembershipRequestsApi? tryForApp() {
    try {
      return MembershipRequestsRepository();
    } catch (_) {
      return null;
    }
  }

  static const String collection = 'membershipRequests';

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(collection);

  @override
  Future<void> request(MembershipRequestRecord request) async {
    final String uid = _auth.currentUser?.uid ?? '';
    if (uid.isEmpty) {
      throw StateError('سجّل دخول الأول، وبعدها ابعت الطلب.');
    }
    // The memberId in the document is the caller's uid, always: the rules
    // refuse a request written in somebody else's name, and a name that
    // disagreed with the caller would be the whole hole.
    await _col.add(<String, dynamic>{
      ...request.toMap(),
      'memberId': uid,
      'status': 'مستني',
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<List<MembershipRequestRecord>> pendingAtGym(String gymId) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _col
        .where('gymId', isEqualTo: gymId)
        .where('status', isEqualTo: 'مستني')
        .get();
    final List<MembershipRequestRecord> out = <MembershipRequestRecord>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        if (MembershipRequestRecord.fromMap(doc.id, doc.data()) != null)
          MembershipRequestRecord.fromMap(doc.id, doc.data())!,
    ];
    out.sort((MembershipRequestRecord a, MembershipRequestRecord b) =>
        b.createdAt.compareTo(a.createdAt));
    return out;
  }

  @override
  Future<MembershipRequestRecord?> newestForMember(String memberId) async {
    if (memberId.isEmpty) {
      return null;
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await _col
        .where('memberId', isEqualTo: memberId)
        .where('status', isEqualTo: 'مستني')
        .get();
    MembershipRequestRecord? newest;
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final MembershipRequestRecord? r =
          MembershipRequestRecord.fromMap(doc.id, doc.data());
      if (r != null && (newest == null || r.createdAt.isAfter(newest.createdAt))) {
        newest = r;
      }
    }
    return newest;
  }

  @override
  Future<void> answer(String requestId, {required String status}) async {
    await _col.doc(requestId).update(<String, dynamic>{'status': status});
  }
}

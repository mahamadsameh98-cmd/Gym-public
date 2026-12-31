// Applications as the database holds them.
//
// One document per application, written by the applicant and nobody else, read
// by the platform admin and by the applicant. Approval is an update the admin
// makes; the applicant can never approve himself, because the rules allow the
// status to change only for an admin.
//
// The kind-specific answers are stored as a map under the keys the form asked
// with, so the review screen shows what that kind was actually asked.

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/admin_dashboard.dart';
import '../providers/providers_repository.dart';
import '../firebase/bounded_read.dart';

class ApplicationCollections {
  static const String applications = 'applications';
}

class ApplicationsRepository {
  ApplicationsRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection(ApplicationCollections.applications);

  /// Writes the applicant's own application. The document carries his uid, so
  /// the rules can check that the writer is the applicant.
  Future<String> submit({
    required String uid,
    required String email,
    required ProviderKind kind,
    required String name,
    required String area,
    required String phone,
    required Map<String, String> answers,
    String note = '',
    double? lat,
    double? lng,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref = _col.doc();
    await ref.set(<String, dynamic>{
      'uid': uid,
      'email': email,
      'kind': kind.name,
      'name': name,
      'area': area,
      'phone': phone,
      'answers': answers,
      'note': note,
      if (lat != null && lng != null) 'lat': lat,
      if (lat != null && lng != null) 'lng': lng,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// The queue: every application still waiting, oldest first. Read by the
  /// admin only, which the rules enforce.
  Stream<List<ProviderApplication>> watchPending() {
    return _col
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt')
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) => snap.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                applicationFromMap(d.id, d.data()))
            .toList());
  }

  /// The applicant's own application, so a screen can say what happened to it.
  Stream<ProviderApplication?> watchMine(String uid) {
    return _col
        .where('uid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) =>
            snap.docs.isEmpty
                ? null
                : applicationFromMap(snap.docs.first.id, snap.docs.first.data()));
  }

  /// Approving or rejecting. The admin's update is the only thing that moves
  /// an application out of the queue.
  ///
  /// Approving also writes the provider and the invite that opens it, in the
  /// same batch: the decision and the door are one write, so the applicant
  /// never ends up approved on paper and still sitting on a pending screen.
  /// A refusal writes nothing but the decision, and neither is ever deleted.
  Future<void> decide(String applicationId, {required bool approve}) async {
    final DocumentReference<Map<String, dynamic>> ref = _col.doc(applicationId);
    final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get().bounded();
    final Map<String, dynamic>? data = snap.data();
    if (data == null) {
      throw StateError('الطلب مش موجود.');
    }
    final WriteBatch batch = _db.batch();
    batch.update(ref, <String, dynamic>{
      'status': approve ? 'approved' : 'rejected',
      'decidedAt': FieldValue.serverTimestamp(),
    });
    if (approve) {
      ProviderKind kind = ProviderKind.gym;
      for (final ProviderKind k in ProviderKind.values) {
        if (k.name == data['kind']) {
          kind = k;
        }
      }
      final ApprovalRecords records = ApprovalRecords(
        applicationId: applicationId,
        uid: (data['uid'] as String?) ?? '',
        email: (data['email'] as String?) ?? '',
        name: (data['name'] as String?) ?? '',
        phone: (data['phone'] as String?) ?? '',
        kind: kind,
        area: (data['area'] as String?) ?? '',
      );
      batch.set(
          _db.collection(ProviderCollections.providers).doc(records.providerId),
          records.provider());
      batch.set(
          _db.collection(ProviderCollections.invites).doc(records.inviteId),
          records.invite());
      // A gym gets its page and its first branch in the same batch. A coach or
      // a nutritionist works from the dashboard alone and needs neither.
      if (kind == ProviderKind.gym) {
        batch.set(
            _db.collection('gyms').doc(records.providerId), records.gym());
        batch.set(
            _db
                .collection('gyms')
                .doc(records.providerId)
                .collection('branches')
                .doc('main'),
            records.branch());
      }
    }
    await batch.commit();
  }

  Future<int> pendingCount() async {
    final AggregateQuerySnapshot snap =
        await _col.where('status', isEqualTo: 'pending').count().get().bounded();
    return snap.count ?? 0;
  }
}

ProviderApplication applicationFromMap(String id, Map<String, dynamic> m) {
  ProviderKind kind = ProviderKind.gym;
  for (final ProviderKind k in ProviderKind.values) {
    if (k.name == m['kind']) {
      kind = k;
    }
  }
  final Map<String, dynamic> rawAnswers =
      (m['answers'] as Map<String, dynamic>?) ?? <String, dynamic>{};
  final DateTime? created =
      m['createdAt'] is Timestamp ? (m['createdAt'] as Timestamp).toDate() : null;
  return ProviderApplication(
    id: id,
    name: (m['name'] ?? '') as String,
    kind: kind,
    area: (m['area'] ?? '') as String,
    phone: (m['phone'] ?? '') as String,
    submitted: _relativeDay(created),
    certificates: <String>[
      for (final MapEntry<String, dynamic> e in rawAnswers.entries)
        if ('${e.value}'.trim().isNotEmpty) '${e.key}: ${e.value}',
      if (((m['note'] ?? '') as String).trim().isNotEmpty)
        (m['note'] as String).trim(),
    ],
    lat: (m['lat'] as num?)?.toDouble(),
    lng: (m['lng'] as num?)?.toDouble(),
    answers: <String, String>{
      for (final MapEntry<String, dynamic> e in rawAnswers.entries)
        e.key: '${e.value}',
    },
  );
}

String _relativeDay(DateTime? at) {
  if (at == null) {
    return 'النهاردة';
  }
  final DateTime now = DateTime.now();
  final int days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(at.year, at.month, at.day))
      .inDays;
  if (days <= 0) {
    return 'النهاردة';
  }
  if (days == 1) {
    return 'من يوم';
  }
  if (days == 2) {
    return 'من يومين';
  }
  return 'من $days أيام';
}

// A provider's own page, and the branch the platform activates.
//
// Two things live here because they are two halves of the same fact: a gym that
// signed up owns a page and a branch, and what it can do depends on whether the
// platform has activated that branch and until when.

import 'package:cloud_firestore/cloud_firestore.dart';
import '../firebase/bounded_read.dart';

/// A provider that signed up in the app, with the page and the branches the
/// approval created for him.
class RealProvider {
  const RealProvider({
    required this.id,
    required this.uid,
    required this.name,
    required this.kind,
    required this.area,
    required this.active,
    required this.gymName,
    required this.branches,
  });

  final String id;
  final String uid;
  final String name;
  final String kind;
  final String area;
  final bool active;

  /// The name on his page, which he may have changed since approval.
  final String gymName;
  final List<RealBranch> branches;

  String get displayName => gymName.isEmpty ? name : gymName;

  /// The nearest end date across his branches: the number the platform chases.
  DateTime? get nearestExpiry {
    DateTime? best;
    for (final RealBranch b in branches) {
      final DateTime? at = b.activatedUntil;
      if (at == null) {
        continue;
      }
      if (best == null || at.isBefore(best)) {
        best = at;
      }
    }
    return best;
  }

  bool get anyActive => branches.any((RealBranch b) => b.active);
}

class RealBranch {
  const RealBranch({
    required this.id,
    required this.name,
    required this.activatedUntil,
  });

  final String id;
  final String name;
  final DateTime? activatedUntil;

  bool get active =>
      activatedUntil != null && activatedUntil!.isAfter(DateTime.now().toUtc());
}

class ProviderPagesRepository {
  ProviderPagesRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static ProviderPagesRepository? tryForApp() {
    try {
      return ProviderPagesRepository();
    } catch (_) {
      return null;
    }
  }

  /// The provider edits his own page. The rules allow it because the document
  /// names him as its owner, and refuse it to everyone else.
  Future<void> savePage(
    String gymId, {
    required String name,
    required String specialties,
    required String area,
  }) async {
    await _db.collection('gyms').doc(gymId).set(<String, dynamic>{
      'name': name,
      'specialties': specialties,
      'area': area,
    }, SetOptions(merge: true));
  }

  /// Every provider that came from a real signup, with his page and branches.
  /// A provider record with no account behind it is not one of these.
  Future<List<RealProvider>> realProviders() async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _db.collection('providers').get().bounded();
    final List<RealProvider> rows = <RealProvider>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs) {
      final Map<String, dynamic> m = d.data();
      final String uid = (m['uid'] as String?) ?? '';
      if (uid.isEmpty) {
        continue;
      }
      final DocumentSnapshot<Map<String, dynamic>> gym =
          await _db.collection('gyms').doc(d.id).get().bounded();
      final QuerySnapshot<Map<String, dynamic>> branches =
          await _db.collection('gyms').doc(d.id).collection('branches').get().bounded();
      rows.add(RealProvider(
        id: d.id,
        uid: uid,
        name: (m['name'] as String?) ?? '',
        kind: (m['kind'] as String?) ?? '',
        area: (m['area'] as String?) ?? '',
        active: (m['active'] as bool?) ?? true,
        gymName: (gym.data()?['name'] as String?) ?? '',
        branches: <RealBranch>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> b in branches.docs)
            RealBranch(
              id: b.id,
              name: (b.data()['name'] as String?) ?? b.id,
              activatedUntil: b.data()['activatedUntil'] is String
                  ? DateTime.tryParse(b.data()['activatedUntil'] as String)
                      ?.toUtc()
                  : null,
            ),
        ],
      ));
    }
    rows.sort((RealProvider a, RealProvider b) =>
        a.displayName.compareTo(b.displayName));
    return rows;
  }

  /// The platform activates one branch for a number of days. The end date is
  /// the only thing stored: a duration is a calculation, an end date is the
  /// fact the gym and the member both read.
  Future<DateTime> activateBranch(
    String gymId,
    String branchId, {
    required int days,
    DateTime? from,
  }) async {
    final DateTime start = (from ?? DateTime.now()).toUtc();
    final DateTime until = start.add(Duration(days: days));
    await _db.collection('gyms').doc(gymId).collection('branches').doc(branchId).set(
      <String, dynamic>{'activatedUntil': until.toIso8601String()},
      SetOptions(merge: true),
    );
    return until;
  }

  /// What the gym itself reads: is this branch activated, and until when.
  Future<DateTime?> activation(String gymId, String branchId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc = await _db
        .collection('gyms')
        .doc(gymId)
        .collection('branches')
        .doc(branchId)
        .get().bounded();
    final Object? v = doc.data()?['activatedUntil'];
    return v is String ? DateTime.tryParse(v)?.toUtc() : null;
  }
}

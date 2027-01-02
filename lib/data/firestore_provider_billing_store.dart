import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/provider_billing.dart';
import 'firebase/bounded_read.dart';

/// The platform's record of who has paid, in the platform's documents.
///
/// It lived in SharedPreferences on the phone that typed it, which its own
/// comment called out as the wrong place: the owner reinstalls, and the record
/// of who paid goes with the app's data. The ledger is the gym's, so it is
/// written under the gym: `gyms/<gymId>/payments/<key>`, where the key is the
/// branch when activation is per branch and the gym itself when it is not.
///
/// The phone copy stays as a cache: a gym with no signal still opens its own
/// billing screen, and the database is what a second device reads.
class FirestoreProviderBillingStore {
  FirestoreProviderBillingStore({FirebaseFirestore? db, FirebaseAuth? auth})
      : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  /// Null when there is no project, which is what a build without Firebase
  /// hands back: the device store is the whole store then, as before.
  static FirestoreProviderBillingStore? tryForApp() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirestoreProviderBillingStore();
  }

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid => _auth.currentUser?.uid ?? '';

  /// Every billing record this gym holds. Empty when nobody is signed in or
  /// the read is refused: a ledger that cannot be read is not a ledger the
  /// screen should invent.
  Future<Map<String, ProviderBilling>> readAll(String providerId) async {
    if (_uid.isEmpty || providerId.isEmpty) {
      return <String, ProviderBilling>{};
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection('gyms')
        .doc(providerId)
        .collection('payments')
        .get()
        .bounded();
    final Map<String, ProviderBilling> out = <String, ProviderBilling>{};
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Map<String, dynamic> m = doc.data();
      final Object? until = m['activeUntil'];
      out[doc.id] = ProviderBilling(
        providerId: m['providerId'] is String
            ? m['providerId'] as String
            : providerId,
        code: m['code'] is String ? m['code'] as String : '',
        activeUntil: until is String ? DateTime.tryParse(until) : null,
        branchId: m['branchId'] is String ? m['branchId'] as String : null,
      );
    }
    return out;
  }

  /// Writes the record where the gym reads it. The document id is the same key
  /// the phone store uses, so the two never disagree about which record is
  /// which.
  Future<void> write(ProviderBilling billing) async {
    if (_uid.isEmpty || billing.providerId.isEmpty) {
      return;
    }
    final String key = billing.branchId ?? billing.providerId;
    await _db
        .collection('gyms')
        .doc(billing.providerId)
        .collection('payments')
        .doc(key)
        .set(<String, dynamic>{
      'providerId': billing.providerId,
      'code': billing.code,
      if (billing.activeUntil != null)
        'activeUntil': billing.activeUntil!.toUtc().toIso8601String(),
      if (billing.branchId != null) 'branchId': billing.branchId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

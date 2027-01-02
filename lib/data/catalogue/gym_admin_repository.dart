import 'package:cloud_firestore/cloud_firestore.dart';

/// Adding a gym to the platform, from the app.
///
/// Until this existed the only way a real gym reached `gyms` was a provider
/// application that an admin approved. That is the right path for a provider
/// who is going to run his own page, and the wrong one for the owner who wants
/// a gym on the list tonight: he had a seeded catalogue or nothing.
///
/// A document written here is a real gym: `seed: false`, no invented provider,
/// and the member's list reads it on any phone.
class GymAdminRepository {
  GymAdminRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Writes the gym and answers its id. The name is the only field the rules
  /// require; everything else the page can show is written when it exists.
  Future<String> createGym({
    required String name,
    String area = '',
    String address = '',
    String phone = '',
  }) async {
    final String clean = name.trim();
    if (clean.isEmpty) {
      throw ArgumentError('a gym needs a name');
    }
    final DocumentReference<Map<String, dynamic>> ref =
        _db.collection('gyms').doc();
    await ref.set(<String, dynamic>{
      'name': clean,
      if (area.trim().isNotEmpty) 'area': area.trim(),
      if (address.trim().isNotEmpty) 'address': address.trim(),
      if (phone.trim().isNotEmpty) 'phone': phone.trim(),
      'seed': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }
}

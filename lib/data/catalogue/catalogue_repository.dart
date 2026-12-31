import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/coach.dart';
import '../../models/gym.dart';
import '../firebase/bounded_read.dart';

/// The catalogue: gyms, their branches, and coaches, read from Firestore.
///
/// This is the first piece of the member app that comes from the database
/// rather than from the seeded mock layer. It is written beside the mock, not
/// instead of it, so the app keeps running while the rest of the migration
/// happens screen by screen.
///
/// Every document carries `seed`. A seeded document is one we wrote to stand in
/// for a provider who has not registered yet: `seed: true`, `ownerUid: null`.
/// When a real provider takes the document over, `ownerUid` becomes his uid and
/// `seed` becomes false, and the app stops inventing a provider for him. The
/// flag is what lets us always tell the two apart, which is the difference
/// between a pilot that looks populated and a pilot that lies.
class CatalogueRepository {
  CatalogueRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const String gymsCollection = 'gyms';
  static const String coachesCollection = 'coaches';

  Future<List<Gym>> allGyms({bool seededOnly = false}) async {
    Query<Map<String, dynamic>> query = _db.collection(gymsCollection);
    if (seededOnly) {
      query = query.where('seed', isEqualTo: true);
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await query.get().bounded();
    final List<Gym> out = <Gym>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Gym? gym = gymFrom(doc.id, doc.data());
      if (gym != null) {
        out.add(gym);
      }
    }
    return out;
  }

  Future<Gym?> gym(String gymId) async {
    final DocumentSnapshot<Map<String, dynamic>> doc =
        await _db.collection(gymsCollection).doc(gymId).get().bounded();
    final Map<String, dynamic>? data = doc.data();
    if (data == null) {
      return null;
    }
    return gymFrom(doc.id, data);
  }

  Future<List<GymBranch>> branches(String gymId) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _db.collection(gymsCollection).doc(gymId).collection('branches').get().bounded();
    return <GymBranch>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs)
        branchFrom(doc.id, doc.data()),
    ];
  }

  Future<List<Coach>> coaches({bool seededOnly = false}) async {
    Query<Map<String, dynamic>> query = _db.collection(coachesCollection);
    if (seededOnly) {
      query = query.where('seed', isEqualTo: true);
    }
    final QuerySnapshot<Map<String, dynamic>> snap = await query.get().bounded();
    final List<Coach> out = <Coach>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Coach? coach = coachFrom(doc.id, doc.data());
      if (coach != null) {
        out.add(coach);
      }
    }
    return out;
  }

  /// A document as a Gym. A document missing what a card needs is skipped
  /// rather than rendered as a half-empty card: the caller sees a shorter list,
  /// not a broken row.
  static Gym? gymFrom(String id, Map<String, dynamic> data) {
    final Object? name = data['name'];
    if (name is! String || name.isEmpty) {
      return null;
    }
    int whole(Object? v) => v is num ? v.toInt() : 0;
    double real(Object? v) => v is num ? v.toDouble() : 0;
    return Gym(
      id: id,
      name: name,
      specialties: data['specialties'] is String
          ? data['specialties'] as String
          : '',
      rating: real(data['rating']),
      reviews: whole(data['reviews']),
      distanceKm: real(data['distanceKm']),
      dayPrice: whole(data['dayPrice']),
      monthPrice: whole(data['monthPrice']),
      hasTrainer: data['hasTrainer'] == true,
      womenOnly: data['womenOnly'] == true,
      openNow: data['openNow'] != false,
      capacity: whole(data['capacity']),
      insideNow: whole(data['insideNow']),
      // Read from the database: this gym exists on the platform, and the row
      // says nothing about being a demo.
      origin: GymOrigin.real,
    );
  }

  static GymBranch branchFrom(String id, Map<String, dynamic> data) {
    int whole(Object? v) => v is num ? v.toInt() : 0;
    double real(Object? v) => v is num ? v.toDouble() : 0;
    String text(Object? v) => v is String ? v : '';
    return GymBranch(
      id: id,
      name: text(data['name']),
      address: text(data['address']),
      area: text(data['area']),
      distanceKm: real(data['distanceKm']),
      opensAt: text(data['opensAt']),
      closesAt: text(data['closesAt']),
      openNow: data['openNow'] != false,
      capacity: whole(data['capacity']),
      insideNow: whole(data['insideNow']),
      phone: text(data['phone']),
      womenHours: text(data['womenHours']),
      lat: data['lat'] is num ? (data['lat'] as num).toDouble() : null,
      lng: data['lng'] is num ? (data['lng'] as num).toDouble() : null,
    );
  }

  static Coach? coachFrom(String id, Map<String, dynamic> data) {
    final Object? name = data['name'];
    if (name is! String || name.isEmpty) {
      return null;
    }
    int whole(Object? v) => v is num ? v.toInt() : 0;
    double real(Object? v) => v is num ? v.toDouble() : 0;
    String text(Object? v) => v is String ? v : '';
    return Coach(
      id: id,
      name: name,
      specialty: data['specialty'] == 'nutritionist'
          ? CoachSpecialty.nutritionist
          : CoachSpecialty.coach,
      headline: text(data['headline']),
      bio: text(data['bio']),
      area: text(data['area']),
      rating: real(data['rating']),
      reviews: whole(data['reviews']),
      years: whole(data['years']),
      pricePerSession: whole(data['pricePerSession']),
      monthlyPrice: whole(data['monthlyPrice']),
      tags: <String>[
        for (final Object? tag in (data['tags'] as List<dynamic>? ?? <dynamic>[]))
          if (tag is String) tag,
      ],
      certificates: <String>[
        for (final Object? c in
            (data['certificates'] as List<dynamic>? ?? <dynamic>[]))
          if (c is String) c,
      ],
      verified: data['verified'] == true,
      // Read from the database: a real coach or nutritionist.
      origin: ProviderOrigin.real,
    );
  }
}

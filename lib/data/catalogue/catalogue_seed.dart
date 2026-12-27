import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/coach.dart';
import '../../models/gym.dart';
import '../api_client.dart';
import 'catalogue_repository.dart';

/// What one tap of the platform owner's seed did.
class CatalogueSeedReport {
  const CatalogueSeedReport({
    required this.gyms,
    required this.branches,
    required this.coaches,
    required this.pinsWritten,
    required this.gymsWithoutPin,
  });

  final int gyms;
  final int branches;
  final int coaches;

  /// How many places got a pin on this run.
  final int pinsWritten;

  /// Gyms left with no pin, because the app has no coordinates for them. Said
  /// out loud rather than filled with a number we made up: a seeded pin that
  /// nobody set is an invented place on the map.
  final List<String> gymsWithoutPin;

  bool get mapIsUsable => gymsWithoutPin.isEmpty;

  String get sentence => gyms == 0
      ? 'مفيش كتالوج يتزرع.'
      : 'زرعنا $gyms جيم و$coaches مدرب و$branches فرع، '
          'و$pinsWritten مكان ليه إحداثيات تجريبية في القاهرة، فالمسافات بتتحسب '
          'منها. أول ما صاحب المكان يحدد موقعه، إحداثياته بتحل مكانها.';
}

/// Writes the catalogue we wrote into Firestore, once, from the app.
///
/// Reachable only by the platform admin, because the rules allow an admin to
/// create a document that says it is seed and refuse a provider who tries. It is
/// idempotent: every document has the id the app already uses, so a second tap
/// rewrites the same documents and changes nothing.
///
/// The source is the catalogue bundled in the app today. That is deliberate: it
/// is the list we wrote, and seeding is the act of moving it into the database
/// where a real provider can later take his document over.
/// Demo places for the catalogue we wrote, so nothing on a screen is a typed
/// distance.
///
/// The owner's decision, and it is the right one: a seeded gym carries real
/// coordinates of a real Cairo neighbourhood, marked seed like the rest of the
/// document, and every distance on the list and the map is computed from them.
/// When a real provider sets his own place, his coordinates replace these. The
/// alternative — no coordinates at all — left the map empty, and the alternative
/// we had before that printed a distance nobody measured.
const Map<String, ({double lat, double lng})> kSeedPlaces =
    <String, ({double lat, double lng})>{
  'iron-house': (lat: 30.0444, lng: 31.2357), // التحرير
  'body-lab': (lat: 30.0626, lng: 31.2497), // وسط البلد
  'elite-gym': (lat: 30.0131, lng: 31.2089), // الدقي
  'fit-zone': (lat: 29.9602, lng: 31.2569), // المعادي
  'gym-24': (lat: 30.0919, lng: 31.3225), // مصر الجديدة
  'c-ahmed': (lat: 30.0500, lng: 31.2400),
  'c-mona': (lat: 30.0700, lng: 31.2500),
  'n-sara': (lat: 29.9700, lng: 31.2500),
  'n-omar': (lat: 30.0800, lng: 31.3200),
};

class CatalogueSeed {
  CatalogueSeed({required this.source, FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final ApiClient source;
  final FirebaseFirestore _db;

  Future<CatalogueSeedReport> run() async {
    final List<Gym> gyms = await source.gyms();
    final List<Coach> coaches = await source.coaches();
    int branches = 0;
    int pins = 0;
    final List<String> noPin = <String>[];

    for (final Gym g in gyms) {
      final GymProfile profile = await source.gymProfile(g.id, includeClosed: true);
      await _db
          .collection(CatalogueRepository.gymsCollection)
          .doc(g.id)
          .set(<String, dynamic>{
        'name': g.name,
        'specialties': g.specialties,
        'rating': g.rating,
        'reviews': g.reviews,
        'distanceKm': g.distanceKm,
        'dayPrice': g.dayPrice,
        'monthPrice': g.monthPrice,
        'hasTrainer': g.hasTrainer,
        'womenOnly': g.womenOnly,
        'capacity': g.capacity,
        'lat': kSeedPlaces[g.id]?.lat,
        'lng': kSeedPlaces[g.id]?.lng,
        'seed': true,
        'ownerUid': null,
      });
      bool anyPin = kSeedPlaces[g.id] != null;
      for (final GymBranch b in profile.branches) {
        await _db
            .collection(CatalogueRepository.gymsCollection)
            .doc(g.id)
            .collection('branches')
            .doc(b.id)
            .set(<String, dynamic>{
          'name': b.name,
          'address': b.address,
          'area': b.area,
          'opensAt': b.opensAt,
          'closesAt': b.closesAt,
          'openNow': b.openNow,
          'capacity': b.capacity,
          'insideNow': b.insideNow,
          'phone': b.phone,
          'womenHours': b.womenHours,
          'lat': b.lat ?? kSeedPlaces[g.id]?.lat,
          'lng': b.lng ?? kSeedPlaces[g.id]?.lng,
        });
        branches++;
        if (b.lat != null || kSeedPlaces[g.id] != null) {
          pins++;
        }
      }
      if (!anyPin) {
        noPin.add(g.name);
      }
    }

    for (final Coach c in coaches) {
      await _db
          .collection(CatalogueRepository.coachesCollection)
          .doc(c.id)
          .set(<String, dynamic>{
        'name': c.name,
        'specialty': c.specialty == CoachSpecialty.nutritionist
            ? 'nutritionist'
            : 'coach',
        'headline': c.headline,
        'bio': c.bio,
        'area': c.area,
        'rating': c.rating,
        'reviews': c.reviews,
        'years': c.years,
        'pricePerSession': c.pricePerSession,
        'monthlyPrice': c.monthlyPrice,
        'tags': c.tags,
        'certificates': c.certificates,
        'verified': c.verified,
        'lat': kSeedPlaces[c.id]?.lat,
        'lng': kSeedPlaces[c.id]?.lng,
        'seed': true,
        'ownerUid': null,
      });
    }

    return CatalogueSeedReport(
      gyms: gyms.length,
      branches: branches,
      coaches: coaches.length,
      pinsWritten: pins,
      gymsWithoutPin: noPin,
    );
  }
}

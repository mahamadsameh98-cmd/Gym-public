// Ads as the database holds them.
//
// One document per ad under `ads`, written by the platform admin and read by
// every member. Impressions are one document per ad, per member, per day,
// created once and never updated: the id is the uniqueness, so a second open
// in the same day cannot count twice.
//
// The mapping lives here rather than on the model, so the ad model stays a
// plain record and the database shape is in one place to read.

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/ad.dart';

/// The collections, named once.
class AdCollections {
  static const String ads = 'ads';
  static const String impressions = 'adStats';

  /// A tap on the ad, counted the same way an impression is: one document per
  /// ad, per member, per day, created once. A member who taps the same ad
  /// twice in a day is one tap, because the second one is not new interest.
  static const String taps = 'adTaps';
}

class AdsRepository {
  AdsRepository({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Every ad the platform has, newest first. A member's screen decides which
  /// ones it may show; this only reads.
  Stream<List<SponsoredAd>> watchAds() {
    return _db
        .collection(AdCollections.ads)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> snap) => snap.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                adFromMap(d.id, d.data()))
            .toList());
  }

  /// The admin writes an ad. The id is the database's, so a retry cannot make
  /// two ads out of one.
  Future<String> create(SponsoredAd ad) async {
    final DocumentReference<Map<String, dynamic>> ref =
        ad.id.isEmpty ? _db.collection(AdCollections.ads).doc() : _db.collection(AdCollections.ads).doc(ad.id);
    await ref.set(<String, dynamic>{
      ...adToMap(ad),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Pausing keeps the record and its history: the ad is switched off, not
  /// deleted, because the impressions it earned are still true.
  Future<void> pause(String adId) async {
    await _db.collection(AdCollections.ads).doc(adId).update(<String, dynamic>{
      'active': false,
      'endedEarly': true,
      'pausedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> resume(String adId) async {
    await _db.collection(AdCollections.ads).doc(adId).update(<String, dynamic>{
      'active': true,
      'endedEarly': false,
      'pausedAt': FieldValue.delete(),
    });
  }

  /// Counts one impression. The document id carries the day, so a second call
  /// on the same day is refused by the rules rather than double counted, and a
  /// refusal here is the expected case, not an error to show anyone.
  Future<bool> recordImpression({
    required String adId,
    required String uid,
    DateTime? at,
  }) async {
    final DateTime when = at ?? DateTime.now();
    final String id = impressionId(adId: adId, uid: uid, at: when);
    try {
      await _db
          .collection(AdCollections.impressions)
          .doc(id)
          .set(<String, dynamic>{
        'adId': adId,
        'uid': uid,
        'day': dayKey(when),
        'at': Timestamp.fromDate(when),
      });
      return true;
    } on FirebaseException catch (e) {
      // Already counted today: the rules refuse an update, which is exactly
      // what stops one member counting the same ad twice in a day.
      if (e.code == 'permission-denied' || e.code == 'already-exists') {
        return false;
      }
      rethrow;
    }
  }

  /// How many impressions an ad has earned. One document per member per day,
  /// so this is a count of documents, not a sum the client controls.
  Future<int> impressionCount(String adId) async {
    final AggregateQuerySnapshot snap = await _db
        .collection(AdCollections.impressions)
        .where('adId', isEqualTo: adId)
        .count()
        .get();
    return snap.count ?? 0;
  }

  /// Counts one tap, once per member per ad per day. False means it was
  /// already counted today, which is the ordinary case and not an error.
  Future<bool> recordTap({
    required String adId,
    required String uid,
    DateTime? at,
  }) async {
    final DateTime when = at ?? DateTime.now();
    final String id = impressionId(adId: adId, uid: uid, at: when);
    try {
      await _db
          .collection(AdCollections.taps)
          .doc(id)
          .set(<String, dynamic>{
        'adId': adId,
        'uid': uid,
        'day': dayKey(when),
        'at': Timestamp.fromDate(when),
      });
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied' || e.code == 'already-exists') {
        return false;
      }
      rethrow;
    }
  }

  static String dayKey(DateTime at) {
    final DateTime d = at.toLocal();
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static String impressionId({
    required String adId,
    required String uid,
    required DateTime at,
  }) =>
      '${adId}_${uid}_${dayKey(at)}';
}

/// The document shape of one ad. Every field the member's card reads is here,
/// and a field that is absent reads as its default rather than throwing, so an
/// older document never breaks a newer build.
Map<String, dynamic> adToMap(SponsoredAd ad) => <String, dynamic>{
      'headline': ad.headline,
      'offer': ad.offer,
      'placement': ad.placement.name,
      'target': ad.target.name,
      'targetRef': ad.targetRef,
      'gymId': ad.gymId,
      'gymName': ad.gymName,
      'media': ad.media.name,
      'imageUrl': ad.imageUrl,
      'videoUrl': ad.videoUrl,
      'links': ad.links,
      'active': ad.active,
      'endedEarly': ad.endedEarly,
      'startsAt': Timestamp.fromDate(ad.startsAt),
      'endsAt': Timestamp.fromDate(ad.endsAt),
      'rotationSeconds': ad.rotationSeconds,
      'budgetEgp': ad.budgetEgp,
      'impressionsCap': ad.impressionsCap,
      'spentEgp': ad.spentEgp,
      if (ad.priceNew != null) 'priceNew': ad.priceNew,
      if (ad.priceOld != null) 'priceOld': ad.priceOld,
      if (ad.countdownEndsAt != null)
        'countdownEndsAt': Timestamp.fromDate(ad.countdownEndsAt!),
      'countdownInHours': ad.countdownInHours,
      'audience': ad.audience.toJson(),
    };

SponsoredAd adFromMap(String id, Map<String, dynamic> m) {
  DateTime? date(Object? v) => v is Timestamp ? v.toDate() : null;
  T byName<T extends Enum>(List<T> values, Object? name, T fallback) {
    for (final T v in values) {
      if (v.name == name) {
        return v;
      }
    }
    return fallback;
  }

  final int? priceNew = (m['priceNew'] as num?)?.toInt();
  final int? priceOld = (m['priceOld'] as num?)?.toInt();
  return SponsoredAd(
    id: id,
    gymId: (m['gymId'] ?? '') as String,
    gymName: (m['gymName'] ?? '') as String,
    headline: (m['headline'] ?? '') as String,
    offer: (m['offer'] ?? '') as String,
    target: byName<AdTarget>(AdTarget.values, m['target'], AdTarget.gym),
    targetRef: (m['targetRef'] ?? '') as String,
    startsAt: date(m['startsAt']) ?? DateTime.now(),
    endsAt: date(m['endsAt']) ?? DateTime.now(),
    active: (m['active'] ?? false) as bool,
    endedEarly: (m['endedEarly'] ?? false) as bool,
    imageUrl: (m['imageUrl'] ?? '') as String,
    media: byName<AdMedia>(AdMedia.values, m['media'], AdMedia.image),
    videoUrl: (m['videoUrl'] ?? '') as String,
    placement:
        byName<AdPlacement>(AdPlacement.values, m['placement'], AdPlacement.top),
    audience: m['audience'] is Map<String, dynamic>
        ? AdAudience.fromJson(m['audience'] as Map<String, dynamic>)
        : const AdAudience(),
    budgetEgp: (m['budgetEgp'] as num?)?.toInt() ?? 0,
    impressionsCap: (m['impressionsCap'] as num?)?.toInt() ?? 0,
    spentEgp: (m['spentEgp'] as num?)?.toInt() ?? 0,
    priceNew: priceNew,
    priceOld: priceOld,
    countdownEndsAt: date(m['countdownEndsAt']),
    countdownInHours: (m['countdownInHours'] ?? false) as bool,
    rotationSeconds: (m['rotationSeconds'] as num?)?.toInt() ?? 5,
    links: ((m['links'] ?? const <dynamic>[]) as List<dynamic>)
        .map((dynamic e) => e.toString())
        .toList(),
  );
}

// What the advertiser is allowed to see about his own ads.
//
// The numbers are counts of documents the app itself wrote: one per member per
// ad per day for a view and the same for a tap. No aggregate is stored and no
// figure is typed anywhere, so the screen cannot drift from what happened.

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/ad.dart';
import '../../models/ad_performance.dart';
import 'ads_repository.dart';
import '../firebase/bounded_read.dart';

class AdsAnalytics {
  AdsAnalytics({FirebaseFirestore? db, this.tooFewViews = AdPerformance.defaultTooFewViews})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// The threshold this reader judges a thin sample by. Production passes
  /// nothing and gets the shipped default.
  final int tooFewViews;

  /// One ad's numbers: how many saw it, how many tapped it, and when the first
  /// and last of those happened.
  Future<AdPerformance> forAd(SponsoredAd ad) async {
    final List<Object?> both = await Future.wait<Object?>(<Future<Object?>>[
      _count(AdCollections.impressions, ad.id),
      _count(AdCollections.taps, ad.id),
      _edge(ad.id, AdCollections.impressions, first: true),
      _edge(ad.id, AdCollections.impressions, first: false),
    ]);
    return AdPerformance(
      ad: ad,
      impressions: both[0] as int,
      taps: both[1] as int,
      firstAt: both[2] as DateTime?,
      lastAt: both[3] as DateTime?,
      tooFewViews: tooFewViews,
    );
  }

  /// Every ad in a list, each with its own numbers. The reads run together so
  /// a screen with five ads is not five round trips in a row.
  Future<List<AdPerformance>> forAds(List<SponsoredAd> ads) =>
      Future.wait<AdPerformance>(ads.map(forAd));

  Future<int> _count(String collection, String adId) async {
    final AggregateQuerySnapshot snap = await _db
        .collection(collection)
        .where('adId', isEqualTo: adId)
        .count()
        .get().bounded();
    return snap.count ?? 0;
  }

  /// The earliest or latest moment an ad was seen, from the documents
  /// themselves rather than from the ad's sold period: the period is what was
  /// bought, this is what happened.
  ///
  /// Read without an order-by and sorted here. An ad has a handful of these
  /// documents, so a server-side sort would buy nothing but a composite index
  /// to deploy and one more way for the screen to break in the advertiser's
  /// hands.
  Future<DateTime?> _edge(String adId, String collection,
      {required bool first}) async {
    final QuerySnapshot<Map<String, dynamic>> snap =
        await _db.collection(collection).where('adId', isEqualTo: adId).get().bounded();
    DateTime? edge;
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final Object? at = doc.data()['at'];
      if (at is! Timestamp) {
        continue;
      }
      final DateTime when = at.toDate();
      if (edge == null || (first ? when.isBefore(edge) : when.isAfter(edge))) {
        edge = when;
      }
    }
    return edge;
  }
}

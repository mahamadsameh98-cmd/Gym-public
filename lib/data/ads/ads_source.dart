// Where the member's ads come from.
//
// With Firebase up the ads are documents the admin wrote, and a new one shows
// up on the member's home without a rebuild. Without Firebase (a widget test,
// the preview harness) they come from the demo record, and nothing is counted,
// because there is no database to count in.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/ad.dart';
import '../api_client.dart';
import 'ads_repository.dart';

abstract class AdsSource {
  Stream<List<SponsoredAd>> watch();

  /// Counts one impression for this member, once per ad per day. Returns false
  /// when it was already counted today, which is the normal case.
  Future<bool> recordImpression(String adId);

  /// Counts one tap, once per member per ad per day. False means it was
  /// already counted today, which is the ordinary case.
  Future<bool> recordTap(String adId);

  static AdsSource forApp(ApiClient api) => Firebase.apps.isEmpty
      ? ApiAdsSource(api)
      : FirestoreAdsSource();

  /// A source that never changes and never counts, for tests and previews.
  static AdsSource fixed(List<SponsoredAd> ads) => _FixedAdsSource(ads);
}

/// The demo record: one read, no counting.
class ApiAdsSource implements AdsSource {
  ApiAdsSource(this._api);

  final ApiClient _api;

  @override
  Stream<List<SponsoredAd>> watch() =>
      _api.ads().asStream().asBroadcastStream();

  @override
  Future<bool> recordImpression(String adId) async => false;

  @override
  Future<bool> recordTap(String adId) async => false;
}

/// The database: the admin's documents, and an impression per member per day.
class FirestoreAdsSource implements AdsSource {
  FirestoreAdsSource({AdsRepository? repository, FirebaseAuth? auth})
      : _repo = repository ?? AdsRepository(),
        _auth = auth ?? FirebaseAuth.instance;

  final AdsRepository _repo;
  final FirebaseAuth _auth;

  @override
  Stream<List<SponsoredAd>> watch() => _repo.watchAds().asBroadcastStream();

  @override
  Future<bool> recordTap(String adId) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      return false;
    }
    return _repo.recordTap(adId: adId, uid: user.uid);
  }

  @override
  Future<bool> recordImpression(String adId) async {
    final String? uid = _auth.currentUser?.uid;
    if (uid == null) {
      return false;
    }
    try {
      return await _repo.recordImpression(adId: adId, uid: uid);
    } catch (_) {
      // A count that fails must never take a member's home down.
      return false;
    }
  }
}

class _FixedAdsSource implements AdsSource {
  _FixedAdsSource(this._ads);

  final List<SponsoredAd> _ads;

  @override
  Stream<List<SponsoredAd>> watch() =>
      Stream<List<SponsoredAd>>.value(_ads).asBroadcastStream();

  @override
  Future<bool> recordImpression(String adId) async => false;

  @override
  Future<bool> recordTap(String adId) async => false;
}

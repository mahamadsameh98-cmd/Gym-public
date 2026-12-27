// The admin's door to the ads collection, and the same door a test or a
// preview uses without a database.
//
// The screens talk to this, never to Firestore directly, so the composer and
// the list can be rendered and tested with no network, while the app itself
// writes to the real collection through the rules that allow only an admin.

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/ad.dart';
import 'ads_repository.dart';

abstract class AdsAdminStore {
  Stream<List<SponsoredAd>> watchAds();

  Future<String> create(SponsoredAd ad);

  Future<void> pause(String adId);

  Future<void> resume(String adId);

  Future<int> impressionCount(String adId);

  /// The store the app uses: Firestore once Firebase is up, memory otherwise
  /// (a widget test, or the preview harness).
  static AdsAdminStore forApp() =>
      Firebase.apps.isEmpty ? MemoryAdsAdminStore() : FirestoreAdsAdminStore();
}

class FirestoreAdsAdminStore implements AdsAdminStore {
  FirestoreAdsAdminStore({AdsRepository? repository})
      : _repo = repository ?? AdsRepository();

  final AdsRepository _repo;

  @override
  Stream<List<SponsoredAd>> watchAds() => _repo.watchAds();

  @override
  Future<String> create(SponsoredAd ad) => _repo.create(ad);

  @override
  Future<void> pause(String adId) => _repo.pause(adId);

  @override
  Future<void> resume(String adId) => _repo.resume(adId);

  @override
  Future<int> impressionCount(String adId) => _repo.impressionCount(adId);
}

/// A store that keeps the ads in memory, so a test or a preview can write one
/// and see it land without a database.
class MemoryAdsAdminStore implements AdsAdminStore {
  MemoryAdsAdminStore({List<SponsoredAd> seed = const <SponsoredAd>[]}) {
    for (final SponsoredAd ad in seed) {
      _rows[ad.id] = ad;
    }
  }

  final Map<String, SponsoredAd> _rows = <String, SponsoredAd>{};
  final StreamController<List<SponsoredAd>> _changes =
      StreamController<List<SponsoredAd>>.broadcast();

  @override
  Stream<List<SponsoredAd>> watchAds() async* {
    yield _all();
    yield* _changes.stream;
  }

  List<SponsoredAd> _all() => _rows.values.toList()
    ..sort((SponsoredAd a, SponsoredAd b) => b.startsAt.compareTo(a.startsAt));

  @override
  Future<String> create(SponsoredAd ad) async {
    final String id = ad.id.isEmpty ? 'AD-${_rows.length + 1}' : ad.id;
    // The row carries the id the store gave it, the way a Firestore document
    // carries its own: an ad whose id is empty in the list cannot be paused.
    _rows[id] = ad.copyWith(id: id);
    _changes.add(_all());
    return id;
  }

  @override
  Future<void> pause(String adId) async {
    final SponsoredAd? ad = _rows[adId];
    if (ad != null) {
      _rows[adId] = ad.copyWith(active: false, endedEarly: true);
      _changes.add(_all());
    }
  }

  @override
  Future<void> resume(String adId) async {
    final SponsoredAd? ad = _rows[adId];
    if (ad != null) {
      _rows[adId] = ad.copyWith(active: true, endedEarly: false);
      _changes.add(_all());
    }
  }

  @override
  Future<int> impressionCount(String adId) async => 0;
}

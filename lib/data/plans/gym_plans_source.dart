import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/plan.dart';

/// Where a gym's plans come from.
///
/// The member's plans screen used to be arithmetic over a seeded list: every
/// gym offered the same four plans at prices derived from its day and month
/// price. That is a demo, not a price list. This is the seam that lets the
/// database answer instead, one gym at a time, without any screen changing.
abstract class GymPlansSource {
  Future<List<PlanOffer>> offers(String gymId);

  /// Writes one plan a gym sells. The plan's id is the document id, so saving
  /// the same plan twice corrects it instead of selling it twice.
  Future<void> save(String gymId, PlanOffer offer);

  /// Removes a plan the gym no longer sells.
  Future<void> remove(String gymId, String planId);
}

/// The database: `gyms/{gymId}/plans`, one document per plan the gym sells.
class FirestoreGymPlansSource implements GymPlansSource {
  FirestoreGymPlansSource({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// Null when there is no project, which is what the app hands the client
  /// when the build has no database: the demo offers stay as they were.
  static GymPlansSource? tryForApp() {
    if (Firebase.apps.isEmpty) {
      return null;
    }
    return FirestoreGymPlansSource();
  }

  final FirebaseFirestore _db;

  static const String gymsCollection = 'gyms';
  static const String plansCollection = 'plans';

  @override
  Future<List<PlanOffer>> offers(String gymId) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(gymsCollection)
        .doc(gymId)
        .collection(plansCollection)
        .get();
    final List<PlanOffer> rows = <PlanOffer>[];
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snap.docs) {
      final PlanOffer? offer = planOfferFrom(doc.id, doc.data());
      if (offer != null) {
        rows.add(offer);
      }
    }
    // The cheapest first is the order every plans screen reads in, and it is
    // the order the database cannot be trusted to keep.
    rows.sort((PlanOffer a, PlanOffer b) => a.price.compareTo(b.price));
    return rows;
  }

  @override
  Future<void> save(String gymId, PlanOffer offer) async {
    await _db
        .collection(gymsCollection)
        .doc(gymId)
        .collection(plansCollection)
        .doc(offer.plan.id)
        .set(planOfferToMap(offer));
  }

  @override
  Future<void> remove(String gymId, String planId) async {
    await _db
        .collection(gymsCollection)
        .doc(gymId)
        .collection(plansCollection)
        .doc(planId)
        .delete();
  }
}

/// A plan as the gym's own editor writes it.
///
/// The same shape [planOfferFrom] reads back, so what the gym saves is what the
/// member sees: a field written here that the reader ignores is a field the gym
/// typed for nothing.
Map<String, dynamic> planOfferToMap(PlanOffer offer) => <String, dynamic>{
      'name': offer.plan.name,
      'price': offer.price,
      'days': offer.plan.days,
      'durationLabel': offer.plan.durationLabel,
      'includesTrainer': offer.plan.includesTrainer,
      'includes': offer.plan.includes,
      if (offer.listPrice != null) 'listPrice': offer.listPrice,
      'badge': offer.badge,
      'note': offer.note,
    };

/// A plan document as the screen reads it. A document missing a name or a price
/// is skipped rather than drawn as a broken card.
PlanOffer? planOfferFrom(String id, Map<String, dynamic> data) {
  final String name = (data['name'] as String? ?? '').trim();
  final Object? rawPrice = data['price'];
  final int price = rawPrice is num ? rawPrice.round() : 0;
  if (name.isEmpty || price <= 0) {
    return null;
  }
  final Object? rawDays = data['days'];
  final int days = rawDays is num ? rawDays.round() : 30;
  final PlanPeriod period = _periodOf(days);
  final Object? list = data['listPrice'];
  final int? listPrice = list is num && list.round() > price ? list.round() : null;
  return PlanOffer(
    plan: Plan(
      id: id,
      name: name,
      durationLabel: (data['durationLabel'] as String? ?? '').trim().isEmpty
          ? _labelOf(period)
          : (data['durationLabel'] as String).trim(),
      period: period,
      includesTrainer: data['includesTrainer'] == true,
      priceOverride: price,
      includes: <String>[
        for (final Object? line in (data['includes'] as List<Object?>?) ??
            const <Object?>[])
          if (line is String && line.trim().isNotEmpty) line.trim(),
      ],
    ),
    price: price,
    listPrice: listPrice,
    badge: (data['badge'] as String? ?? '').trim(),
    note: (data['note'] as String? ?? '').trim(),
  );
}

PlanPeriod _periodOf(int days) {
  if (days <= 1) {
    return PlanPeriod.daily;
  }
  if (days <= 20) {
    return PlanPeriod.halfMonth;
  }
  if (days <= 45) {
    return PlanPeriod.monthly;
  }
  return PlanPeriod.yearly;
}

String _labelOf(PlanPeriod period) {
  switch (period) {
    case PlanPeriod.daily:
      return 'يوم';
    case PlanPeriod.halfMonth:
      return 'أسبوعين';
    case PlanPeriod.monthly:
      return 'شهر';
    case PlanPeriod.yearly:
      return 'سنة';
  }
}

/// A source a test can hand in: rows by gym id, no database.
class MemoryGymPlansSource implements GymPlansSource {
  MemoryGymPlansSource([Map<String, List<PlanOffer>>? rows])
      : rows = rows ?? <String, List<PlanOffer>>{};

  final Map<String, List<PlanOffer>> rows;

  @override
  Future<List<PlanOffer>> offers(String gymId) async =>
      List<PlanOffer>.of(rows[gymId] ?? const <PlanOffer>[]);

  @override
  Future<void> save(String gymId, PlanOffer offer) async {
    final List<PlanOffer> atGym = rows.putIfAbsent(gymId, () => <PlanOffer>[]);
    atGym.removeWhere((PlanOffer o) => o.plan.id == offer.plan.id);
    atGym.add(offer);
  }

  @override
  Future<void> remove(String gymId, String planId) async {
    rows[gymId]?.removeWhere((PlanOffer o) => o.plan.id == planId);
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/gym.dart';
import '../../models/plan.dart';
import '../firebase/bounded_read.dart';
import '../plans/gym_plans_source.dart';
import 'catalogue_repository.dart';

/// One gym's page, read from the database.
///
/// The member's list has come from `gyms` for a while, but the page behind a
/// row still came from the mock: a real gym opened onto invented photos, an
/// invented about, and prices nobody wrote. This reads the same document the
/// list read, its branches, and the plans the gym sells, and hands the screen
/// the same shape it already draws.
///
/// A gym that is not in the database answers null, and the screen keeps the
/// mock row it was showing. That is what makes the switch safe to turn on: the
/// demo rows still open, and only a real row changes where it comes from.
class FirestoreGymPage {
  const FirestoreGymPage({required this.profile, required this.offers});

  final GymProfile profile;
  final List<PlanOffer> offers;

  static Future<FirestoreGymPage?> load(
    String gymId, {
    FirebaseFirestore? db,
  }) async {
    final FirebaseFirestore firestore = db ?? FirebaseFirestore.instance;
    final CatalogueRepository catalogue = CatalogueRepository(db: firestore);
    final Gym? gym = await catalogue.gym(gymId);
    if (gym == null) {
      return null;
    }

    final DocumentSnapshot<Map<String, dynamic>> doc =
        await firestore.collection('gyms').doc(gymId).get().bounded();
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};

    final QuerySnapshot<Map<String, dynamic>> branches = await firestore
        .collection('gyms')
        .doc(gymId)
        .collection('branches')
        .get()
        .bounded();

    List<PlanOffer> offers = const <PlanOffer>[];
    try {
      offers = await FirestoreGymPlansSource(db: firestore).offers(gymId);
    } on Object {
      // A gym with no plans yet is a gym with no prices, not a broken page.
      offers = const <PlanOffer>[];
    }

    String text(Object? v) => v is String ? v : '';
    List<String> strings(Object? v) => <String>[
          if (v is List<Object?>)
            for (final Object? row in v)
              if (row is String && row.trim().isNotEmpty) row.trim(),
        ];

    return FirestoreGymPage(
      profile: GymProfile(
        gym: gym,
        about: text(data['about']),
        branches: <GymBranch>[
          for (final QueryDocumentSnapshot<Map<String, dynamic>> b
              in branches.docs)
            CatalogueRepository.branchFrom(b.id, b.data()),
        ],
        amenities: <Amenity>[
          for (final String label in strings(data['amenities']))
            Amenity(id: label, label: label),
        ],
        policies: strings(data['policies']),
        gymType: text(data['gymType']),
        contactPhone: text(data['phone']),
        socialUrl: text(data['social']),
      ),
      offers: offers,
    );
  }
}

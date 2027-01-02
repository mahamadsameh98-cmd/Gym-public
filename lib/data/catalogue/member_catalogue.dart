// The member's list of gyms, from both places a gym can live.
//
// An approved application writes a real document to `gyms/<id>`. Until this
// existed, the member's list was served entirely by the demo catalogue, so an
// approval was real and invisible: the admin's queue was the database, the
// member's list was the mock, and nothing connected them. The emulator could
// never show that, because with no Firebase both ends are the mock.
//
// So the member's list now reads the database and the demo list, and says which
// row is which. A real row replaces a demo row with the same id rather than
// sitting beside it, and the demo rows stay until the owner deletes them,
// labelled on their face.

import 'package:firebase_core/firebase_core.dart';

import '../../models/coach.dart';
import '../../models/gym.dart';
import '../api_client.dart';
import '../demo_flags.dart';
import 'catalogue_repository.dart';

class MemberCatalogue {
  /// [realGyms] is the database read, injected so a test can hand in rows
  /// without a Firebase app: a test that needed Firebase would be the very
  /// mock-versus-mock shape this file exists to end.
  MemberCatalogue({
    required ApiClient api,
    Future<List<Gym>> Function()? realGyms,
    Future<List<Coach>> Function()? realCoaches,
    bool? includeDemo,
  })  : _api = api,
        // A build on real data does not carry the seeded rows at all: the list
        // is the database's, and a demo gym beside a real one is a member
        // walking to an address that does not exist. The switch follows the
        // build's own answer to "is this sample data", and a test can hand in
        // either side.
        _includeDemo = includeDemo ?? (demoData && !firestoreGyms),
        _realCoaches = realCoaches ??
            (Firebase.apps.isEmpty ? null : CatalogueRepository().coaches),
        // No Firebase app means no database to read: the demo list is the
        // whole list, exactly as before this existed. An injected reader is
        // used whether or not Firebase is up, which is how a test gets one end
        // of the chain real.
        _realGyms = realGyms ??
            (Firebase.apps.isEmpty ? null : CatalogueRepository().allGyms);

  final ApiClient _api;

  /// Whether the demo rows are part of the list.
  final bool _includeDemo;
  final Future<List<Gym>> Function()? _realGyms;
  final Future<List<Coach>> Function()? _realCoaches;

  /// Every gym the member may see, nearest first.
  ///
  /// The demo list is read first and always: it is what the app shows when
  /// there is no database, and it is what the member sees while the database
  /// read is still in flight or fails. A failure of the real read is not an
  /// error the member has to handle: he gets the list he would have got before
  /// this existed, minus the real rows.
  Future<List<Gym>> gyms({GymQuery query = const GymQuery()}) async {
    final List<Gym> demo =
        _includeDemo ? await _api.gyms(query: query) : const <Gym>[];
    final Future<List<Gym>> Function()? read = _realGyms;
    if (read == null) {
      return demo;
    }
    List<Gym> real;
    try {
      real = await read();
    } catch (_) {
      return demo;
    }
    return mergeGyms(demo: demo, real: real, query: query);
  }

  /// Every coach and nutritionist the member may see: the demo list plus the
  /// ones that exist in the database, a real row replacing a seeded row with
  /// the same id. The screen splits coaches from nutritionists after this, and
  /// sorts promoted placement above the star order, so the merge does not
  /// impose an order of its own.
  Future<List<Coach>> coaches() async {
    final List<Coach> demo =
        _includeDemo ? await _api.coaches() : const <Coach>[];
    final Future<List<Coach>> Function()? read = _realCoaches;
    if (read == null) {
      return demo;
    }
    List<Coach> real;
    try {
      real = await read();
    } catch (_) {
      return demo;
    }
    return mergeCoaches(demo: demo, real: real);
  }

  /// The same merge for a list that came from somewhere else, such as the home
  /// feed's nearby rows. The demo rows are whatever the caller already has.
  Future<List<Gym>> mergeInto(List<Gym> demo,
      {GymQuery query = const GymQuery()}) async {
    if (!_includeDemo) {
      demo = const <Gym>[];
    }
    final Future<List<Gym>> Function()? read = _realGyms;
    if (read == null) {
      return demo;
    }
    List<Gym> real;
    try {
      real = await read();
    } catch (_) {
      return demo;
    }
    return mergeGyms(demo: demo, real: real, query: query);
  }
}

/// The merge itself, pure so it can be tested without a database or a client.
///
/// Rules, in order:
///  - a real row wins over a demo row with the same id, so an approved gym that
///    happens to share an id with a seeded one shows the real name and prices;
///  - the whole list is nearest first, demo rows and real rows alike, because
///    distance ordering is the rule everywhere and a new gym is not a special
///    case;
///  - a row with no distance sorts last and is not silently given one;
///  - the search text filters the real rows the same way it filters the demo
///    ones, because the demo list arrives already filtered.
List<Gym> mergeGyms({
  required List<Gym> demo,
  required List<Gym> real,
  GymQuery query = const GymQuery(),
}) {
  final Map<String, Gym> byId = <String, Gym>{};
  final List<String> order = <String>[];
  for (final Gym g in demo) {
    byId[g.id] = g;
    order.add(g.id);
  }
  for (final Gym g in real) {
    if (!_matches(g, query)) {
      continue;
    }
    byId[g.id] = g;
    if (!order.contains(g.id)) {
      order.add(g.id);
    }
  }
  final List<Gym> merged = <Gym>[
    for (final String id in order)
      if (_matches(byId[id]!, query)) byId[id]!,
  ];
  merged.sort((Gym a, Gym b) {
    // A gym with no distance is not "at zero kilometres": it is a gym we
    // cannot place, so it goes after the ones we can.
    final bool aKnown = a.distanceKm > 0;
    final bool bKnown = b.distanceKm > 0;
    if (aKnown != bKnown) {
      return aKnown ? -1 : 1;
    }
    return a.distanceKm.compareTo(b.distanceKm);
  });
  return merged;
}

/// The coach merge, pure for the same reason as [mergeGyms]: a real provider
/// replaces a seeded row with the same id, and the seeded rows keep their order
/// while the real ones follow. The screen sorts what it shows, so this only has
/// to be total and predictable.
List<Coach> mergeCoaches({
  required List<Coach> demo,
  required List<Coach> real,
}) {
  final Map<String, Coach> byId = <String, Coach>{
    for (final Coach c in demo) c.id: c,
  };
  final List<String> order = <String>[for (final Coach c in demo) c.id];
  for (final Coach c in real) {
    byId[c.id] = c;
    if (!order.contains(c.id)) {
      order.add(c.id);
    }
  }
  return <Coach>[for (final String id in order) byId[id]!];
}

bool _matches(Gym gym, GymQuery query) {
  final String text = query.search.trim().toLowerCase();
  if (text.isEmpty) {
    return true;
  }
  return gym.name.toLowerCase().contains(text) ||
      gym.specialties.toLowerCase().contains(text);
}

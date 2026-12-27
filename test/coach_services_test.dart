// What the coach sells is written once and read by the public profile and the
// booking flow from the same list, and a service that would confuse a member is
// refused before it is saved.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/coach_services_store.dart';
import 'package:gym_reach/models/coach_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

CoachSessionOffer _offer({
  String id = 's-1',
  String title = 'حصة فردية',
  SessionKind kind = SessionKind.single,
  int sessions = 1,
  int price = 350,
  int? durationDays,
}) =>
    CoachSessionOffer(
      id: id,
      kind: kind,
      title: title,
      sessions: sessions,
      price: price,
      durationDays: durationDays,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('what he saved is what comes back, including the period', () async {
    final CoachServicesStore store = MemoryCoachServicesStore();
    await store.save('c-ahmed', <CoachSessionOffer>[
      _offer(),
      _offer(
          id: 's-pack4',
          title: 'باقة 4 حصص',
          kind: SessionKind.pack,
          sessions: 4,
          price: 1200,
          durationDays: 30),
    ]);

    final List<CoachSessionOffer> read = await store.offers('c-ahmed');
    expect(read.length, 2);
    expect(read[1].durationDays, 30);
    expect(read[1].perSession, 300);
  });

  test('a stored service survives a restart through prefs', () async {
    final PrefsCoachServicesStore store = PrefsCoachServicesStore();
    await store.save('c-ahmed', <CoachSessionOffer>[_offer(price: 400)]);
    // A second instance reads the same prefs, which is what a restart is.
    final List<CoachSessionOffer> read =
        await PrefsCoachServicesStore().offers('c-ahmed');
    expect(read.single.price, 400);
  });

  test('a coach with nothing saved has no services, not seeded ones', () async {
    final CoachServicesStore store = MemoryCoachServicesStore();
    expect(await store.offers('c-new'), isEmpty);
  });

  test('a package with no period is refused, and says why', () {
    final CoachSessionOffer pack = _offer(
        kind: SessionKind.pack, sessions: 4, price: 1200, durationDays: null);
    expect(CoachServiceRules.publishable(pack), isFalse);
    expect(CoachServiceRules.problem(pack), contains('مدة'));
  });

  test('a nameless or free service is refused', () {
    expect(CoachServiceRules.problem(_offer(title: '  ')), isNotNull);
    expect(CoachServiceRules.problem(_offer(price: 0)), isNotNull);
    expect(CoachServiceRules.problem(_offer(sessions: 0)), isNotNull);
  });

  test('a single session needs no period and is publishable', () {
    expect(CoachServiceRules.publishable(_offer()), isTrue);
  });
}

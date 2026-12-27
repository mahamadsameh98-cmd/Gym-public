// The member's list, with one end real.
//
// The bug this guards is a chain with both ends in the mock: the admin approves
// a gym in the database and the member's list is served by the demo catalogue,
// so the approval is real and invisible. Here the real end is a list handed in
// from outside the demo client — the database read — and the demo end is the
// client's own list. The merge is what has to hold.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/gyms/gyms_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/catalogue/member_catalogue.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:gym_reach/models/gym.dart';

Gym _gym(
  String id,
  String name, {
  double distanceKm = 1.0,
  GymOrigin origin = GymOrigin.demo,
  String specialties = 'حديد',
}) =>
    Gym(
      id: id,
      name: name,
      specialties: specialties,
      rating: 4.5,
      reviews: 10,
      distanceKm: distanceKm,
      dayPrice: 100,
      monthPrice: 800,
      origin: origin,
    );

Coach _coach(
  String id,
  String name,
  CoachSpecialty specialty, {
  ProviderOrigin origin = ProviderOrigin.demo,
}) =>
    Coach(
      id: id,
      name: name,
      specialty: specialty,
      headline: '',
      bio: '',
      area: 'المعادي',
      years: 5,
      pricePerSession: 300,
      tags: const <String>[],
      certificates: const <String>[],
      origin: origin,
    );

void main() {
  test('an approved gym from the database appears on the member list', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Gym> demo = await api.gyms();
    final MemberCatalogue catalogue = MemberCatalogue(
      api: api,
      realGyms: () async => <Gym>[
        _gym('p-app-1', 'جيم المعادي الجديد', distanceKm: 0.4, origin: GymOrigin.real),
      ],
    );

    final List<Gym> rows = await catalogue.gyms();

    expect(rows.length, demo.length + 1);
    final Gym approved =
        rows.firstWhere((Gym g) => g.id == 'p-app-1');
    expect(approved.origin, GymOrigin.real);
    // And it is not at the end of the list for being new: it is nearest.
    expect(rows.first.id, 'p-app-1');
    // The seeded rows are still there and still say they are demo.
    expect(rows.where((Gym g) => g.origin == GymOrigin.demo).length, demo.length);
  });

  test('a real row replaces the demo row with the same id, it does not double it',
      () {
    final List<Gym> merged = mergeGyms(
      demo: <Gym>[_gym('g-1', 'جيم تجريبي'), _gym('g-2', 'جيم تاني')],
      real: <Gym>[_gym('g-1', 'أيرون هاوس', origin: GymOrigin.real)],
    );
    expect(merged.length, 2);
    expect(merged.first.name, 'أيرون هاوس');
    expect(merged.first.origin, GymOrigin.real);
    expect(merged.last.name, 'جيم تاني');
  });

  test('a real gym with no distance sorts last, not first', () {
    final List<Gym> merged = mergeGyms(
      demo: <Gym>[_gym('g-1', 'قريب', distanceKm: 2.0)],
      real: <Gym>[
        _gym('p-1', 'بعيد ومش معروف', distanceKm: 0, origin: GymOrigin.real),
        _gym('p-2', 'أقرب', distanceKm: 0.5, origin: GymOrigin.real),
      ],
    );
    // Nearest first across both sources; the one we cannot place is last.
    expect(merged.map((Gym g) => g.id).toList(),
        <String>['p-2', 'g-1', 'p-1']);
  });

  test('the search box filters the real rows too', () {
    final List<Gym> merged = mergeGyms(
      demo: <Gym>[_gym('g-1', 'أيرون هاوس')],
      real: <Gym>[_gym('p-1', 'جيم النادي', specialties: 'سباحة', origin: GymOrigin.real)],
      query: const GymQuery(search: 'سباحة'),
    );
    expect(merged.map((Gym g) => g.id).toList(), <String>['p-1']);
  });

  test('with no database reader at all the member still gets the demo list',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Gym> demo = await api.gyms();
    // Without a Firebase app the catalogue never reads the database at all;
    // this checks the reader it would call cannot throw into the screen.
    final MemberCatalogue catalogue = MemberCatalogue(
      api: api,
      realGyms: () async => throw StateError('no database'),
    );
    final List<Gym> rows = await catalogue.gyms();
    expect(rows.length, demo.length);
  });

  test('an approved coach and an approved nutritionist both reach the member',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Coach> demo = await api.coaches();
    final MemberCatalogue catalogue = MemberCatalogue(
      api: api,
      realCoaches: () async => <Coach>[
        _coach('p-app-c', 'مدرب جديد', CoachSpecialty.coach,
            origin: ProviderOrigin.real),
        _coach('p-app-n', 'أخصائية جديدة', CoachSpecialty.nutritionist,
            origin: ProviderOrigin.real),
      ],
    );

    final List<Coach> rows = await catalogue.coaches();

    expect(rows.length, demo.length + 2);
    final Coach coach = rows.firstWhere((Coach c) => c.id == 'p-app-c');
    final Coach nutritionist = rows.firstWhere((Coach c) => c.id == 'p-app-n');
    expect(coach.origin, ProviderOrigin.real);
    expect(nutritionist.specialty, CoachSpecialty.nutritionist);
    expect(rows.where((Coach c) => c.origin == ProviderOrigin.demo).length,
        demo.length);
  });

  test('a real coach replaces the seeded row with the same id', () {
    final List<Coach> merged = mergeCoaches(
      demo: <Coach>[
        _coach('c-1', 'مدرب تجريبي', CoachSpecialty.coach),
        _coach('c-2', 'مدرب تاني', CoachSpecialty.coach),
      ],
      real: <Coach>[
        _coach('c-1', 'أحمد شعبان', CoachSpecialty.coach,
            origin: ProviderOrigin.real),
      ],
    );
    expect(merged.length, 2);
    expect(merged.first.name, 'أحمد شعبان');
    expect(merged.first.origin, ProviderOrigin.real);
  });

  testWidgets('the card says which rows are seeded and which are real',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final List<Gym> demo = await api.gyms();
    final MemberCatalogue catalogue = MemberCatalogue(
      api: api,
      realGyms: () async => <Gym>[
        _gym('p-app-9', 'جيم حقيقي', distanceKm: 0.3, origin: GymOrigin.real),
      ],
    );

    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: GymsScreen(api: api, catalogue: catalogue),
      ),
    ));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }

    // Every seeded row carries the label; the real one does not.
    expect(find.byKey(const Key('gym-demo-tag')), findsNWidgets(demo.length));
    expect(find.text('جيم حقيقي'), findsOneWidget);
  });
}

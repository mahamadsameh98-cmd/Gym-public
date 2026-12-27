// The branch on the profile opens the app's own map.
//
// The card used to build a Google Maps URL and hand it to another app: the
// member left the app he was reading, and his branch search went to a company
// this build uses for nothing else. The map here is flutter_map over
// OpenStreetMap tiles, which needs no key and bills nobody.
//
// A branch with no verified pin gets no link at all: a button that opens a map
// at no particular place is a button that does nothing.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/gym_profile/widgets/branch_card.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

GymBranch _branch({double? lat, double? lng, String phone = ''}) => GymBranch(
      id: 'b1',
      name: 'فرع المعادي',
      address: '٥ شارع ٢٧٠، المعادي',
      area: 'المعادي',
      distanceKm: 1.4,
      opensAt: '07:00',
      closesAt: '23:00',
      lat: lat,
      lng: lng,
      phone: phone,
    );

Future<void> _pump(
  WidgetTester tester,
  BranchCard card,
) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: SingleChildScrollView(child: card),
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('a branch with a pin opens the app map, not another app',
      (WidgetTester tester) async {
    int taps = 0;
    await _pump(
      tester,
      BranchCard(
        branch: _branch(lat: 29.9602, lng: 31.2569),
        onBook: () {},
        onMap: () => taps++,
      ),
    );

    expect(find.text('افتح الموقع على الخريطة'), findsOneWidget);
    await tester.tap(find.byKey(const Key('branch-map-b1')));
    expect(taps, 1);
  });

  testWidgets('a branch with a number shows it and dials it', (
    WidgetTester tester,
  ) async {
    int calls = 0;
    await _pump(
      tester,
      BranchCard(
        branch: _branch(phone: '02 2735 1144'),
        onBook: () {},
        onCall: () => calls++,
      ),
    );

    expect(find.text('02 2735 1144'), findsOneWidget);
    await tester.tap(find.byKey(const Key('branch-call-b1')));
    expect(calls, 1);
  });

  testWidgets('a branch with no number has no call line', (
    WidgetTester tester,
  ) async {
    await _pump(
      tester,
      BranchCard(
        branch: _branch(),
        onBook: () {},
        onCall: null,
      ),
    );

    expect(find.byKey(const Key('branch-call-b1')), findsNothing);
  });

  testWidgets('a branch with no pin offers no map link',
      (WidgetTester tester) async {
    await _pump(
      tester,
      BranchCard(
        branch: _branch(),
        onBook: () {},
        onMap: null,
      ),
    );

    expect(find.text('افتح الموقع على الخريطة'), findsNothing);
    expect(find.byKey(const Key('branch-map-b1')), findsNothing);
  });
}

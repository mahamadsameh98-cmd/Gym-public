// The member's card, showing what the gym wrote in the database.
//
// These hold the two facts he paid for: his membership at that gym, and the
// visits behind it. The card takes its two futures, so the test proves what the
// card says rather than how a database answers.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/member_ledger_repository.dart';
import 'package:gym_reach/features/membership_card/membership_card_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Widget _app(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (_, Widget? c) =>
            Directionality(textDirection: TextDirection.rtl, child: c!),
        home: Scaffold(body: child),
      ),
    );

MembershipRecord _membership({String status = 'شغال'}) => MembershipRecord(
      memberId: 'uid-1',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      planName: 'شهري',
      status: status,
      startedAt: DateTime.utc(2026, 12, 1),
      endsAt: DateTime.utc(2027, 1, 1),
      priceEgp: 2000,
      memberName: 'محمد',
    );

void main() {
  testWidgets('the card names the gym, the plan and the last visit',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(GymMembershipCard(
      membership: Future<MembershipRecord?>.value(_membership()),
      visits: Future<List<VisitRecord>>.value(<VisitRecord>[
        VisitRecord(
          id: 'v1',
          memberId: 'uid-1',
          gymId: 'iron-house',
          at: DateTime.utc(2026, 12, 17, 18, 5),
          minutes: 62,
        ),
      ]),
    )));
    await tester.pumpAndSettle();

    expect(find.text('أيرون هاوس'), findsOneWidget);
    expect(find.textContaining('شهري'), findsOneWidget);
    expect(find.byKey(const Key('card-gym-membership')), findsOneWidget);
    expect(find.byKey(const Key('card-last-visit')), findsOneWidget);
  });

  testWidgets('a membership with no visits says so', (WidgetTester tester) async {
    await tester.pumpWidget(_app(GymMembershipCard(
      membership: Future<MembershipRecord?>.value(_membership()),
      visits: Future<List<VisitRecord>>.value(const <VisitRecord>[]),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('card-visits-empty')), findsOneWidget);
  });

  testWidgets('no membership draws nothing rather than an empty card',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(GymMembershipCard(
      membership: Future<MembershipRecord?>.value(null),
      visits: Future<List<VisitRecord>>.value(const <VisitRecord>[]),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('card-gym-membership')), findsNothing);
    expect(find.text('أيرون هاوس'), findsNothing);
  });

  testWidgets('a finished membership says «خلص», not a green tag',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(GymMembershipCard(
      membership: Future<MembershipRecord?>.value(_membership(status: 'خلص')),
      visits: Future<List<VisitRecord>>.value(const <VisitRecord>[]),
    )));
    await tester.pumpAndSettle();

    expect(find.text('خلص'), findsOneWidget);
  });
}

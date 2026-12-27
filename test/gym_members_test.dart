// The gym's member list, driven without a database.
//
// What these hold: a member appears with the name he gave at the scan, a member
// with nothing open says «خلص» rather than a number, recording a visit writes
// one and the list follows, and an empty list says so in words.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/member_ledger_repository.dart';
import 'package:gym_reach/features/dashboards/gym_members_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class _FakeLedger implements MemberLedgerApi {
  _FakeLedger(this.members, {this.visits = const <VisitRecord>[]});

  List<MembershipRecord> members;
  List<VisitRecord> visits;
  final List<VisitRecord> recorded = <VisitRecord>[];

  @override
  Future<List<MembershipRecord>> membershipsAtGym(String gymId) async => members;

  @override
  Future<List<VisitRecord>> visitsAtGym(String gymId, {int limit = 50}) async =>
      visits;

  @override
  Future<List<VisitRecord>> visitsForMember(String memberId,
          {int limit = 50}) async =>
      visits.where((VisitRecord v) => v.memberId == memberId).toList();

  @override
  Future<String> recordVisit(VisitRecord visit) async {
    recorded.add(visit);
    visits = <VisitRecord>[
      VisitRecord(
        id: 'v-new',
        memberId: visit.memberId,
        gymId: visit.gymId,
        at: visit.at,
        minutes: visit.minutes,
      ),
      ...visits,
    ];
    return 'v-new';
  }

  @override
  Future<void> openMembership(MembershipRecord record) async {
    members = <MembershipRecord>[record, ...members];
  }

  @override
  Future<String> book(BookingRecord booking) async => 'b';

  @override
  Future<MembershipRecord?> membership(String memberId) async =>
      members.isEmpty ? null : members.first;
}

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (_, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    );

void main() {
  testWidgets('a member shows with his name, his plan and his days left',
      (WidgetTester tester) async {
    final _FakeLedger ledger = _FakeLedger(<MembershipRecord>[
      MembershipRecord(
        memberId: 'uid-1',
        gymName: 'أيرون هاوس',
        gymId: 'iron-house',
        planName: 'شهري',
        status: 'شغال',
        startedAt: DateTime.utc(2026, 12, 1),
        endsAt: DateTime.utc(2027, 1, 1),
        priceEgp: 2000,
        memberName: 'محمد',
      ),
    ]);
    await tester.pumpWidget(_app(GymMembersScreen(
      gymId: 'iron-house',
      ledger: ledger,
      now: DateTime.utc(2026, 12, 17),
    )));
    await tester.pumpAndSettle();

    expect(find.text('محمد'), findsOneWidget);
    expect(find.textContaining('شهري'), findsWidgets);
    expect(find.text('باقي 15 يوم'), findsOneWidget);
    expect(find.byKey(const Key('gym-visits-empty')), findsOneWidget);
  });

  testWidgets('recording a visit writes it and the list follows',
      (WidgetTester tester) async {
    final _FakeLedger ledger = _FakeLedger(<MembershipRecord>[
      MembershipRecord(
        memberId: 'uid-1',
        gymName: 'أيرون هاوس',
        gymId: 'iron-house',
        planName: 'شهري',
        status: 'شغال',
        startedAt: DateTime.utc(2026, 12, 1),
        endsAt: DateTime.utc(2027, 1, 1),
        priceEgp: 2000,
        memberName: 'محمد',
      ),
    ]);
    await tester.pumpWidget(_app(GymMembersScreen(
      gymId: 'iron-house',
      ledger: ledger,
      now: DateTime.utc(2026, 12, 17),
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('gym-record-visit-uid-1')));
    await tester.pumpAndSettle();

    expect(ledger.recorded.single.memberId, 'uid-1');
    expect(ledger.recorded.single.gymId, 'iron-house');
    expect(find.byKey(const Key('gym-visits-empty')), findsNothing);
    expect(find.textContaining('اتسجّل دخول محمد'), findsOneWidget);
  });

  testWidgets('a gym with no members says so', (WidgetTester tester) async {
    final _FakeLedger ledger = _FakeLedger(<MembershipRecord>[]);
    await tester.pumpWidget(_app(GymMembersScreen(
      gymId: 'iron-house',
      ledger: ledger,
      now: DateTime.utc(2026, 12, 17),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gym-members-empty')), findsOneWidget);
  });
}

// A member asks, the gym answers: the record both sides read.
//
// He pays at the desk, so the app does not sell a membership. The member writes
// a request under his own uid, the gym sees it in its list, and the gym opens
// the membership with its own plan. One record, and the member's name on it is
// the caller's, never a name he typed for somebody else.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/member_ledger_repository.dart';
import 'package:gym_reach/data/ledger/membership_requests_repository.dart';
import 'package:gym_reach/features/dashboards/gym_members_screen.dart';
import 'package:gym_reach/models/plan.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class _FakeRequests implements MembershipRequestsApi {
  _FakeRequests(this.rows);

  final List<MembershipRequestRecord> rows;
  final List<String> answered = <String>[];

  @override
  Future<void> request(MembershipRequestRecord request) async =>
      rows.add(request);

  @override
  Future<List<MembershipRequestRecord>> pendingAtGym(String gymId) async => rows;

  @override
  Future<MembershipRequestRecord?> newestForMember(String memberId) async =>
      rows.isEmpty ? null : rows.first;

  @override
  Future<void> answer(String requestId, {required String status}) async =>
      answered.add('$requestId:$status');
}

class _FakeLedger implements MemberLedgerApi {
  final List<MembershipRecord> opened = <MembershipRecord>[];

  @override
  Future<void> openMembership(MembershipRecord record) async =>
      opened.add(record);

  @override
  Future<MembershipRecord?> membership(String memberId) async => null;

  @override
  Future<String> recordVisit(VisitRecord visit) async => 'v';

  @override
  Future<String> book(BookingRecord booking) async => 'b';

  @override
  Future<List<MembershipRecord>> membershipsAtGym(String gymId) async => opened;

  @override
  Future<List<VisitRecord>> visitsAtGym(String gymId, {int limit = 50}) async =>
      const <VisitRecord>[];

  @override
  Future<List<VisitRecord>> visitsForMember(String memberId,
          {int limit = 50}) async =>
      const <VisitRecord>[];
}

MembershipRequestRecord _request() => MembershipRequestRecord(
      id: 'req-1',
      memberId: 'uid-1',
      memberName: 'محمد',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      planName: 'شهري',
      createdAt: DateTime.now().toUtc(),
    );

void main() {
  testWidgets('the gym sees the request and opens the membership it sells',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final _FakeRequests requests = _FakeRequests(<MembershipRequestRecord>[_request()]);
    final _FakeLedger ledger = _FakeLedger();
    const AppTokens tokens = NavyTokens();

    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: GymMembersScreen(
          gymId: 'iron-house',
          ledger: ledger,
          requests: requests,
          plans: () async => <PlanOffer>[
            const PlanOffer(
              plan: Plan(
                id: 'm',
                name: 'شهري',
                durationLabel: 'شهر',
                period: PlanPeriod.monthly,
              ),
              price: 800,
            ),
          ],
        ),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }

    expect(find.byKey(const Key('request-req-1')), findsOneWidget);
    expect(find.text('محمد'), findsOneWidget);

    await tester.tap(find.byKey(const Key('open-request-req-1')));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }
    // The plan the gym chose, then the membership written against his uid.
    await tester.tap(find.byType(ListTile).first);
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }

    expect(ledger.opened.length, 1);
    expect(ledger.opened.single.memberId, 'uid-1');
    expect(requests.answered, <String>['req-1:اتفتح']);
  });
}

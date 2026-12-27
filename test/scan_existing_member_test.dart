// The desk, for a member who already pays this gym.
//
// Two things the scan must not get wrong: a member who is already subscribed is
// at the desk to train, not to buy the same membership again (the record is
// keyed by his uid, so writing again would replace his dates), and a phone whose
// reader cannot see a code must still let the gym type it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/member_ledger_repository.dart';
import 'package:gym_reach/data/ledger/provider_links_repository.dart';
import 'package:gym_reach/features/dashboards/scan_member_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class _FakeLinks implements ProviderLinksApi {
  _FakeLinks({this.confirmAs = 'uid-member'});

  final String? confirmAs;
  final List<String> scanned = <String>[];

  @override
  Future<ProviderLink> requestLink({
    required String providerId,
    required String providerName,
    required String scannedCode,
  }) async {
    scanned.add(scannedCode);
    return ProviderLink(
      providerId: providerId,
      providerName: providerName,
      codeHash: providerLinkHashOf(scannedCode),
      state: ProviderLinkState.pending,
    );
  }

  @override
  Future<void> publishCodeHash({required String uid, required String code}) async {}

  @override
  Future<List<ProviderLink>> pendingForHash(String codeHash) async =>
      const <ProviderLink>[];

  @override
  Future<void> confirm({
    required ProviderLink link,
    required String uid,
    String name = '',
  }) async {}

  @override
  Future<ProviderLink?> confirmedLink({
    required String providerId,
    required String codeHash,
  }) async {
    final String? uid = confirmAs;
    if (uid == null) {
      return null;
    }
    return ProviderLink(
      providerId: providerId,
      providerName: 'أيرون هاوس',
      codeHash: codeHash,
      state: ProviderLinkState.confirmed,
      memberId: uid,
      memberName: 'محمد',
    );
  }
}

class _FakeLedger implements MemberLedgerApi {
  _FakeLedger({this.existing});

  final MembershipRecord? existing;
  final List<VisitRecord> visits = <VisitRecord>[];
  final List<MembershipRecord> opened = <MembershipRecord>[];

  @override
  Future<MembershipRecord?> membership(String memberId) async => existing;

  @override
  Future<void> openMembership(MembershipRecord record) async =>
      opened.add(record);

  @override
  Future<String> recordVisit(VisitRecord visit) async {
    visits.add(visit);
    return 'v-1';
  }

  @override
  Future<String> book(BookingRecord booking) async => 'b-1';

  @override
  Future<List<MembershipRecord>> membershipsAtGym(String gymId) async =>
      existing == null ? <MembershipRecord>[] : <MembershipRecord>[existing!];

  @override
  Future<List<VisitRecord>> visitsAtGym(String gymId, {int limit = 50}) async =>
      visits;

  @override
  Future<List<VisitRecord>> visitsForMember(String memberId,
          {int limit = 50}) async =>
      visits;
}

MembershipRecord _record() => MembershipRecord(
      memberId: 'uid-member',
      gymId: 'p-iron',
      gymName: 'أيرون هاوس',
      planName: 'شهري',
      status: 'شغال',
      startedAt: DateTime.now().toUtc().subtract(const Duration(days: 3)),
      endsAt: DateTime.now().toUtc().add(const Duration(days: 27)),
      priceEgp: 2000,
      memberName: 'محمد',
    );

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (BuildContext context, Widget? child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    tester.takeException();
  }
}

void main() {
  testWidgets('a member who already subscribes is a check-in, not a sale',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final _FakeLinks links = _FakeLinks();
    final _FakeLedger ledger = _FakeLedger(existing: _record());

    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-iron',
      providerName: 'أيرون هاوس',
      links: links,
      ledger: ledger,
      codeSource: (BuildContext _) async => const ScanOutcome.scanned('GR-1'),
      pollEvery: const Duration(milliseconds: 40),
    )));
    await tester.tap(find.text('افتح الكاميرا'));
    await _settle(tester);

    // He is named as an existing subscriber, and the desk offers the visit.
    expect(find.byKey(const Key('scan-existing-membership')), findsOneWidget);
    expect(find.byKey(const Key('scan-record-visit')), findsOneWidget);
    // The sale is not the first thing on the screen any more.
    expect(find.byKey(const Key('scan-open-membership')), findsNothing);

    await tester.tap(find.byKey(const Key('scan-record-visit')));
    await _settle(tester);
    expect(ledger.visits.length, 1);
    expect(ledger.visits.single.memberId, 'uid-member');
    expect(ledger.opened, isEmpty);
  });

  testWidgets('a typed code follows the same path as a scanned one',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final _FakeLinks links = _FakeLinks();
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-iron',
      providerName: 'أيرون هاوس',
      links: links,
      pollEvery: const Duration(milliseconds: 40),
    )));

    await tester.enterText(
        find.byKey(const Key('scan-manual-code')), 'GR-1234-01');
    await tester.tap(find.byKey(const Key('scan-manual-submit')));
    await _settle(tester);

    // The reader failing is a reason to type the code, not to turn the member
    // away: the same request is written, from the same hash.
    expect(links.scanned, <String>['GR-1234-01']);
  });
}

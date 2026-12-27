// The last two of the five, from the platform's side and the gym's side.
//
// What these hold: a provider who signed up in the app appears in the platform
// list as himself and not as demo data, with his branch and its end date; the
// platform's activate writes against that branch for the days it was given; and
// a gym whose branch is not activated is told so on the scan screen instead of
// being quietly unable to sell.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/provider_links_repository.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:gym_reach/data/providers/provider_pages_repository.dart';
import 'package:gym_reach/features/dashboards/platform_subscriptions_screen.dart';
import 'package:gym_reach/features/dashboards/scan_member_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePages implements ProviderPagesRepository {
  _FakePages(this.rows);

  List<RealProvider> rows;
  final List<String> activated = <String>[];

  @override
  Future<List<RealProvider>> realProviders() async => rows;

  @override
  Future<DateTime> activateBranch(String gymId, String branchId,
      {required int days, DateTime? from}) async {
    activated.add('$gymId|$branchId|$days');
    return DateTime.now().toUtc().add(Duration(days: days));
  }

  @override
  Future<DateTime?> activation(String gymId, String branchId) async => null;

  @override
  Future<void> savePage(String gymId,
      {required String name,
      required String specialties,
      required String area}) async {}
}

class _FakeLinks implements ProviderLinksApi {
  @override
  Future<ProviderLink> requestLink({
    required String providerId,
    required String providerName,
    required String scannedCode,
  }) async =>
      throw UnimplementedError();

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
  }) async =>
      null;
}

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (_, Widget? c) =>
            Directionality(textDirection: TextDirection.rtl, child: c!),
        home: home,
      ),
    );

void main() {
  testWidgets('a real signup appears under its kind, with its branch',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com', name: 'محمد');
    final _FakePages pages = _FakePages(<RealProvider>[
      const RealProvider(
        id: 'p-newgym',
        uid: 'uid-newgym',
        name: 'جيم جديد',
        kind: 'gym',
        area: 'المعادي',
        active: true,
        gymName: 'جيم جديد',
        branches: <RealBranch>[
          RealBranch(id: 'main', name: 'الفرع الرئيسي', activatedUntil: null),
        ],
      ),
    ]);

    await tester.pumpWidget(_app(
      PlatformSubscriptionsScreen(api: api, pages: pages),
    ));
    await tester.pumpAndSettle();

    expect(find.text('سجلوا من التطبيق'), findsOneWidget);
    expect(find.text('جيم جديد'), findsWidgets);
    expect(find.textContaining('الفرع الرئيسي'), findsWidgets);
    expect(find.text('مفعّلش'), findsWidgets);

    // The platform activates it for 90 days, against that branch.
    await tester.tap(find.byKey(const Key('real-activate-p-newgym-main')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('real-days-90')));
    await tester.pumpAndSettle();

    expect(pages.activated.single, 'p-newgym|main|90');
  });

  testWidgets('a gym whose branch is not activated is told so on the scan screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-newgym',
      providerName: 'جيم جديد',
      links: _FakeLinks(),
      branchActivatedUntil: Future<DateTime?>.value(null),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('scan-branch-inactive')), findsOneWidget);
    expect(find.textContaining('مش مفعّل'), findsOneWidget);
  });

  testWidgets('an activated branch says nothing about activation',
      (WidgetTester tester) async {
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-newgym',
      providerName: 'جيم جديد',
      links: _FakeLinks(),
      branchActivatedUntil: Future<DateTime?>.value(
          DateTime.now().toUtc().add(const Duration(days: 30))),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('scan-branch-inactive')), findsNothing);
  });
}

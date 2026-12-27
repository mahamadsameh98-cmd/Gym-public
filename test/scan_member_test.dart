// The gym's side of a scan, driven without a camera and without a database.
//
// What these hold: the screen never claims to know who the member is before he
// accepts, the request it writes carries no identity, and the confirmation is
// what changes the screen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/provider_links_repository.dart';
import 'package:gym_reach/features/dashboards/scan_member_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class _FakeLinks implements ProviderLinksApi {
  _FakeLinks({this.codeToConfirm});

  /// The member's uid, once "he" accepts. Null means he has not yet.
  String? codeToConfirm;
  final List<String> scanned = <String>[];
  final List<String> writtenHashes = <String>[];
  ProviderLink? _link;

  @override
  Future<ProviderLink> requestLink({
    required String providerId,
    required String providerName,
    required String scannedCode,
  }) async {
    scanned.add(scannedCode);
    final ProviderLink link = ProviderLink(
      providerId: providerId,
      providerName: providerName,
      codeHash: providerLinkHashOf(scannedCode),
      state: ProviderLinkState.pending,
    );
    writtenHashes.add(link.codeHash);
    _link = link;
    return link;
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
    final String? uid = codeToConfirm;
    if (uid == null) {
      return null;
    }
    return ProviderLink(
      providerId: providerId,
      codeHash: codeHash,
      state: ProviderLinkState.confirmed,
      memberId: uid,
    );
  }

  ProviderLink? get last => _link;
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
  testWidgets('a scan asks the member, and says it does not know him yet',
      (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks();
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-iron',
      providerName: 'أيرون هاوس',
      links: links,
      codeSource: (BuildContext _) async =>
          const ScanOutcome.scanned('GR-ABCD2345'),
      pollEvery: const Duration(milliseconds: 40),
    )));

    expect(find.text('ابدأ بالكاميرا'), findsOneWidget);
    expect(find.textContaining('مش بنعرف مين هو غير لما هو يقبل'), findsOneWidget);

    await tester.tap(find.text('افتح الكاميرا'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));

    // The request carries the hash of the code and nothing else about him.
    expect(links.scanned, <String>['GR-ABCD2345']);
    expect(links.writtenHashes.single, providerLinkHashOf('GR-ABCD2345'));
    expect(find.text('مستنيين موافقة العضو'), findsOneWidget);
    expect(find.byKey(const Key('scan-linked')), findsNothing);

    // He has not accepted: the screen still says it is waiting.
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('مستنيين موافقة العضو'), findsOneWidget);

    // He accepts on his own device.
    links.codeToConfirm = 'uid-member';
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(find.byKey(const Key('scan-linked')), findsOneWidget);
    expect(find.text('العضو وافق'), findsOneWidget);
  });

  testWidgets('a camera that never opened says so and does not blame the code',
      (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks();
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-iron',
      providerName: 'أيرون هاوس',
      links: links,
      codeSource: (BuildContext _) async => const ScanOutcome.notReady(),
      pollEvery: const Duration(milliseconds: 40),
    )));

    await tester.tap(find.text('افتح الكاميرا'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // Nothing was written, nothing is blamed on the member's code, and the
    // screen says what is actually happening and offers the retry.
    expect(links.scanned, isEmpty);
    expect(find.text('الكاميرا مفتحتش'), findsOneWidget);
    expect(find.textContaining('كود العضو سليم'), findsOneWidget);
    expect(find.textContaining('مفيش تطابق'), findsNothing);
    expect(find.text('افتح الكاميرا'), findsOneWidget);
  });

  testWidgets('a reader that failed says so rather than showing a blank camera',
      (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks();
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-iron',
      providerName: 'أيرون هاوس',
      links: links,
      codeSource: (BuildContext _) async => const ScanOutcome.failed(),
      pollEvery: const Duration(milliseconds: 40),
    )));

    await tester.tap(find.text('افتح الكاميرا'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(links.scanned, isEmpty);
    expect(find.textContaining('قارئ الأكواد ماشتغلش'), findsOneWidget);
    expect(find.text('افتح الكاميرا'), findsOneWidget);
  });

  testWidgets('a cancelled scan writes nothing', (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks();
    await tester.pumpWidget(_app(ScanMemberScreen(
      providerId: 'p-iron',
      providerName: 'أيرون هاوس',
      links: links,
      codeSource: (BuildContext _) async => const ScanOutcome.cancelled(),
      pollEvery: const Duration(milliseconds: 40),
    )));

    await tester.tap(find.text('افتح الكاميرا'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(links.scanned, isEmpty);
    expect(find.text('ابدأ بالكاميرا'), findsOneWidget);
  });
}

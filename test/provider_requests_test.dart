// The member's decision, driven without a database.
//
// What these hold: the member sees who asked before anything is written, the
// confirmation writes his own uid and nothing else, an empty list says so
// plainly, and a failed confirmation says so instead of pretending it worked.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/provider_links_repository.dart';
import 'package:gym_reach/features/account/provider_requests_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class _FakeLinks implements ProviderLinksApi {
  _FakeLinks(this.pending, {this.failConfirm = false});

  List<ProviderLink> pending;
  bool failConfirm;
  final List<String> confirmedWith = <String>[];
  /// Every call in order, so a test can hold the order the screen does them in.
  final List<String> calls = <String>[];
  String? publishedUid;
  String? publishedCode;

  @override
  Future<void> publishCodeHash({
    required String uid,
    required String code,
  }) async {
    publishedUid = uid;
    publishedCode = code;
    calls.add('publish');
  }

  @override
  Future<List<ProviderLink>> pendingForHash(String codeHash) async {
    calls.add('read');
    return List<ProviderLink>.of(pending);
  }

  @override
  Future<ProviderLink> requestLink({
    required String providerId,
    required String providerName,
    required String scannedCode,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> confirm({
    required ProviderLink link,
    required String uid,
    String name = '',
  }) async {
    if (failConfirm) {
      throw StateError('nope');
    }
    confirmedWith.add(uid);
    pending = pending
        .where((ProviderLink l) => l.providerId != link.providerId)
        .toList();
  }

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
        builder: (_, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: home,
      ),
    );

void main() {
  testWidgets('the member sees who asked and accepts', (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks(<ProviderLink>[
      const ProviderLink(
        providerId: 'p-iron',
        providerName: 'أيرون هاوس',
        codeHash: 'h',
        state: ProviderLinkState.pending,
      ),
    ]);
    await tester.pumpWidget(_app(ProviderRequestsScreen(
      uid: 'uid-member',
      name: 'محمد',
      code: 'GR-ABCD2345',
      links: links,
    )));
    await tester.pumpAndSettle();

    expect(find.text('أيرون هاوس'), findsOneWidget);
    expect(find.textContaining('مش هيشوف حاجة عنك'), findsOneWidget);

    await tester.tap(find.byKey(const Key('provider-request-accept-p-iron')));
    await tester.pumpAndSettle();

    // His own uid is what was written, once.
    expect(links.confirmedWith, <String>['uid-member']);
    // And the request is gone from the list.
    expect(find.text('أيرون هاوس'), findsNothing);
    expect(find.byKey(const Key('provider-requests-empty')), findsOneWidget);
  });

  testWidgets('his code hash is on his own document before he reads',
      (WidgetTester tester) async {
    // The rule that lets him see a request compares the hash on his own
    // account document. A screen that read first would be refused every time,
    // so the write comes first, and this holds that order.
    final _FakeLinks links = _FakeLinks(<ProviderLink>[]);
    await tester.pumpWidget(_app(ProviderRequestsScreen(
      uid: 'uid-member',
      name: 'محمد',
      code: 'GR-ABCD2345',
      links: links,
    )));
    await tester.pumpAndSettle();

    expect(links.calls.first, 'publish');
    expect(links.calls.contains('read'), isTrue);
    expect(links.publishedUid, 'uid-member');
    // The code itself is never stored, only its hash.
    expect(links.publishedCode, 'GR-ABCD2345');
  });

  testWidgets('no requests says so instead of showing an empty box',
      (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks(<ProviderLink>[]);
    await tester.pumpWidget(_app(ProviderRequestsScreen(
      uid: 'uid-member',
      name: 'محمد',
      code: 'GR-ABCD2345',
      links: links,
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('provider-requests-empty')), findsOneWidget);
    expect(find.textContaining('مفيش طلبات دلوقتي'), findsOneWidget);
  });

  testWidgets('a failed confirmation is not reported as success',
      (WidgetTester tester) async {
    final _FakeLinks links = _FakeLinks(
      <ProviderLink>[
        const ProviderLink(
          providerId: 'p-iron',
          providerName: 'أيرون هاوس',
          codeHash: 'h',
          state: ProviderLinkState.pending,
        ),
      ],
      failConfirm: true,
    );
    await tester.pumpWidget(_app(ProviderRequestsScreen(
      uid: 'uid-member',
      name: 'محمد',
      code: 'GR-ABCD2345',
      links: links,
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('provider-request-accept-p-iron')));
    await tester.pumpAndSettle();

    expect(find.textContaining('مقدرناش نسجّل موافقتك'), findsOneWidget);
    expect(find.text('أيرون هاوس'), findsOneWidget);
  });
}

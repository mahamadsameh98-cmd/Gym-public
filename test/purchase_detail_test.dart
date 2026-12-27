// One purchase, opened: what it is, from when to when, what is left, its code,
// and the 24-hour window as a rule rather than a greyed-out button.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ledger/purchase_code.dart';
import 'package:gym_reach/features/membership_card/purchase_detail_screen.dart';
import 'package:gym_reach/models/member_subscription.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

MemberSubscription _period({
  DateTime? startedAt,
  DateTime? canceledAt,
}) {
  final DateTime start = startedAt ?? DateTime.now().subtract(const Duration(hours: 2));
  return MemberSubscription(
    memberId: 'm-1',
    gymId: 'iron-house',
    gymName: 'أيرون هاوس',
    startedAt: start,
    endsAt: start.add(const Duration(days: 30)),
    canceledAt: canceledAt,
  );
}

Widget _screen(MemberSubscription p, {DateTime? now, Future<void> Function()? onCancel}) {
  const AppTokens tokens = NavyTokens();
  return TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext context, Widget? child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: PurchaseDetailScreen(period: p, now: now, onCancel: onCancel),
    ),
  );
}

void main() {
  testWidgets('the purchase opens with its dates, what is left and its code',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final MemberSubscription p = _period();
    await tester.pumpWidget(_screen(p));
    await tester.pumpAndSettle();

    expect(find.text('أيرون هاوس'), findsOneWidget);
    expect(find.text('اللي فاضل'), findsOneWidget);
    expect(find.textContaining('يوم'), findsWidgets);
    expect(find.byKey(const Key('purchase-code')), findsOneWidget);
    expect(find.text(purchaseCodeFor(p)), findsOneWidget);
  });

  testWidgets('inside the first day the cancel is there, and it is small',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(_screen(_period(), onCancel: () async {}));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('purchase-cancel')), findsOneWidget);
  });

  testWidgets('after the window the control is gone, not disabled',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final MemberSubscription old =
        _period(startedAt: DateTime.now().subtract(const Duration(days: 3)));
    await tester.pumpWidget(_screen(old, onCancel: () async {}));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('purchase-cancel')), findsNothing);
  });

  test('the window is 24 hours from the purchase, and not a moment after', () {
    final MemberSubscription p = _period(startedAt: DateTime.utc(2026, 12, 17, 9));
    expect(canCancelPurchase(p, DateTime.utc(2026, 12, 17, 9, 1)), isTrue);
    expect(canCancelPurchase(p, DateTime.utc(2026, 12, 18, 8, 59)), isTrue);
    expect(canCancelPurchase(p, DateTime.utc(2026, 12, 18, 9, 1)), isFalse);
    // A purchase already ended cannot be ended again.
    expect(
      canCancelPurchase(
        _period(
          startedAt: DateTime.utc(2026, 12, 17, 9),
          canceledAt: DateTime.utc(2026, 12, 17, 10),
        ),
        DateTime.utc(2026, 12, 17, 11),
      ),
      isFalse,
    );
  });

  test('the code names the purchase and is the same every time', () {
    final MemberSubscription p = _period(startedAt: DateTime.utc(2026, 12, 17, 9));
    expect(purchaseCodeFor(p), purchaseCodeFor(_period(startedAt: DateTime.utc(2026, 12, 17, 21))));
    expect(purchaseCodeFor(p), startsWith('GR-'));
    expect(purchaseCodeFor(p), contains('20261217'));
  });
}

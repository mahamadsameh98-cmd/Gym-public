// One purchase, opened.
//
// Every row in «اللي اشتريته» opens to something: what it is, from whom, from
// when to when, what is left, and the code that names it. A row that opens to
// nothing is the same fault as a button that leads nowhere.

import 'package:flutter/material.dart';

import '../../data/ledger/purchase_code.dart';
import '../../models/member_subscription.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

class PurchaseDetailScreen extends StatelessWidget {
  const PurchaseDetailScreen({
    super.key,
    required this.period,
    this.onCancel,
    this.now,
  });

  final MemberSubscription period;

  /// Ends the purchase early. Null when the window has passed, and the control
  /// is then absent rather than disabled.
  final Future<void> Function()? onCancel;

  /// The clock, injected so the window can be tested without waiting a day.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final DateTime at = now ?? DateTime.now();
    final bool running = !period.canceled &&
        period.endsOn.add(const Duration(days: 1)).isAfter(at);
    final int left = daysLeftOn(period, at);
    final bool cancellable = onCancel != null && canCancelPurchase(period, at);

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(
              title: 'اشتراك جيم',
              subtitle: period.gymName,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  children: <Widget>[
                    _row(t, 'من', fullDate(period.startedAt)),
                    _row(t, 'لحد', fullDate(period.endsOn)),
                    _row(
                      t,
                      'اللي فاضل',
                      period.canceled
                          ? 'اتلغى'
                          : (running ? '$left يوم' : 'خلص'),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Tag(
                        label: period.canceled
                            ? 'ملغي'
                            : (running ? 'شغال' : 'خلص'),
                        tone: period.canceled
                            ? TagTone.danger
                            : (running ? TagTone.action : TagTone.neutral),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  children: <Widget>[
                    Text('كود الشراء', style: AppText.label(t, size: 14)),
                    const SizedBox(height: AppSpace.md),
                    SelectableText(
                      purchaseCodeFor(period),
                      key: const Key('purchase-code'),
                      style: AppText.title(t, size: 16),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      // The code names the purchase. It is not a key: anyone
                      // holding a picture of it gets nothing.
                      'الكود بيعرّف الشراء ده، ومش بيفتح حاجة لوحده.',
                      textAlign: TextAlign.center,
                      style: AppText.meta(t, size: 13),
                    ),
                  ],
                ),
              ),
            ),
            if (cancellable)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.lg,
                  AppSpace.lg,
                  AppSpace.xxl,
                ),
                child: Column(
                  children: <Widget>[
                    // A small control, not a prominent one: the member came
                    // here to look at what he bought, not to be sold the exit.
                    AppButton(
                      key: const Key('purchase-cancel'),
                      label: 'إلغاء الشراء',
                      tone: AppButtonTone.ghost,
                      expand: false,
                      arrow: false,
                      onPressed: () async {
                        final NavigatorState nav = Navigator.of(context);
                        await onCancel!();
                        nav.pop();
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الإلغاء متاح أول 24 ساعة بس من وقت الشراء.',
                      textAlign: TextAlign.center,
                      style: AppText.meta(t, size: 13),
                    ),
                  ],
                ),
              )
            else
              const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
    );
  }

  Widget _row(AppTokens t, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: <Widget>[
            Text(label, style: AppText.meta(t, size: 13)),
            const Spacer(),
            Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: AppText.label(t, size: 14)),
            ),
          ],
        ),
      );
}

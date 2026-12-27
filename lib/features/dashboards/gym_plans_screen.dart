import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/platform_settings.dart';
import '../../models/subscription_plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The platform's plans, as the gym sees them.
///
/// A plan is a duration and a price. The old price is the monthly rate times
/// the months and the saving is computed from the two, so the gym reads a
/// number the arithmetic produced, never a figure someone typed. A plan with no
/// discount shows no old price at all.
class GymPlansScreen extends StatefulWidget {
  const GymPlansScreen({
    super.key,
    required this.api,
    required this.gymId,
    this.gymName = '',
  });

  final ApiClient api;
  final String gymId;
  final String gymName;

  @override
  State<GymPlansScreen> createState() => _GymPlansScreenState();
}

class _GymPlansScreenState extends State<GymPlansScreen> {
  PlatformSettings? _settings;
  int? _selectedMonths;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final PlatformSettings settings = await widget.api.platformSettings();
    if (!mounted) {
      return;
    }
    setState(() {
      // Nothing is preselected: a gym that taps through without reading must
      // not end up on the shortest plan by default.
      _settings = settings;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final PlatformSettings? settings = _settings;
    final List<SubscriptionPlan> plans = settings?.plans ?? <SubscriptionPlan>[];
    final int monthly = settings?.monthlyRate ?? 0;
    SubscriptionPlan? chosen;
    for (final SubscriptionPlan p in plans) {
      if (p.months == _selectedMonths) {
        chosen = p;
      }
    }
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(
              title: 'اشتراكك على المنصة',
              subtitle: widget.gymName.isEmpty
                  ? 'اختار المدة اللي تناسبك'
                  : widget.gymName,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
              child: Text(
                'المدد والأسعار دي بتاعت المنصة، وكل جيم بيشوف نفس الأرقام. '
                'السعر القديم هو سعر الشهر في عدد الشهور، والتوفير محسوب منه.',
                key: const Key('gym-plans-note'),
                style: AppText.meta(t, size: 13),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (settings == null)
              Center(child: CircularProgressIndicator(color: t.action))
            else if (plans.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: SurfaceCard(
                  child: Text('المنصة لسه محددتش خطط.',
                      key: const Key('gym-plans-empty'),
                      style: AppText.body(t)),
                ),
              )
            else
              for (final SubscriptionPlan plan in plans)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                  child: _planCard(t, plan, monthly),
                ),
            const SizedBox(height: AppSpace.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      chosen == null
                          ? 'اختار مدة من اللي فوق.'
                          : 'الخطة اللي اخترتها: ${chosen.durationLabel} · ${egp(chosen.price)}',
                      key: const Key('gym-plans-chosen'),
                      style: AppText.label(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'الدفع لسه مش مبني في النسخة دي، فمفيش فلوس بتتحصل هنا. '
                      'أول ما InstaPay يشتغل، هتدفع على الخطة اللي تختارها.',
                      key: const Key('gym-plans-payment-pending'),
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 10),
                    const AppButton(
                      key: Key('gym-plans-pay'),
                      label: 'كمّل الدفع',
                      arrow: false,
                      expand: false,
                      onPressed: null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xl),
          ],
        ),
      ),
    );
  }

  Widget _planCard(AppTokens t, SubscriptionPlan plan, int monthly) {
    final bool on = plan.months == _selectedMonths;
    final int? old = plan.hasDiscountFrom(monthly)
        ? plan.oldPriceFrom(monthly)
        : null;
    final int? percent = plan.savingsPercentFrom(monthly);
    return InkWell(
      key: Key('gym-plan-${plan.months}'),
      borderRadius: AppRadius.cardAll,
      onTap: () => setState(() => _selectedMonths = plan.months),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: on ? t.actionSoft : t.card,
          borderRadius: AppRadius.cardAll,
          border: Border.all(
            color: on ? t.action : t.border,
            width: on ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(plan.durationLabel, style: AppText.label(t, size: 14)),
                  const SizedBox(height: 2),
                  // A wrap, not a row: the old price drops under the new
                  // one at 360dp instead of running past the card's edge.
                  Wrap(
                    spacing: 8,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(egp(plan.price),
                          key: Key('gym-plan-price-${plan.months}'),
                          style: AppText.h2(t, size: 17)),
                      if (old != null) ...<Widget>[
                        Text(
                          egp(old),
                          key: Key('gym-plan-old-${plan.months}'),
                          style: AppText.meta(t, size: 13).copyWith(
                            decoration: TextDecoration.lineThrough,
                            color: t.textFaint,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (percent != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: t.action,
                  borderRadius: AppRadius.pillAll,
                ),
                child: Text(
                  // The number is isolated so the percent sign stays after
                  // the digits in a right-to-left line.
                  'وفّر \u2066$percent%\u2069',
                  key: Key('gym-plan-saving-${plan.months}'),
                  style: AppText.caption(t, size: 13).copyWith(
                    color: t.onAction,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (on) ...<Widget>[
              const SizedBox(width: 8),
              // A tick for the chosen plan. No chevron: the row does not open
              // a page, it selects.
              GymIcon(GymIcons.check, size: 15, color: t.action),
            ],
          ],
        ),
      ),
    );
  }
}

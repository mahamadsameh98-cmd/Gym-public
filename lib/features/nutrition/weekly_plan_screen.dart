import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/entitlements/entitlements.dart';
import '../../models/nutrition_plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/day_strip.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/premium_badge.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The week as the nutritionist wrote it: pick the day, read the meals, and see
/// how the day sits against the target. Read-only on the member's side; the
/// nutritionist writes it from their own view.
class WeeklyPlanScreen extends StatefulWidget {
  const WeeklyPlanScreen({super.key, required this.api, this.memberId = 'me'});

  final ApiClient api;

  /// The signed-in member's own plan unless a screen says otherwise.
  final String memberId;

  @override
  State<WeeklyPlanScreen> createState() => _WeeklyPlanScreenState();
}

class _WeeklyPlanScreenState extends State<WeeklyPlanScreen> {
  late Future<WeeklyPlan> _plan = widget.api.weeklyPlan(widget.memberId);
  int _day = 0;

  @override
  Widget build(BuildContext context) {
    // Part of the tracking layer, which is premium: the screen still renders,
    // marked, and says what premium adds instead of disappearing.
    return EntitlementGate(
      api: widget.api,
      feature: Feature.meals,
      title: 'خطة الأكل',
      subtitle: 'من طبقة المتابعة',
      builder: (BuildContext _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<WeeklyPlan>(
          future: _plan,
          builder: (BuildContext context, AsyncSnapshot<WeeklyPlan> snap) {
            final WeeklyPlan? plan = snap.data;
            if (plan == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _plan = widget.api.weeklyPlan(widget.memberId);
                }),
              );
            }
            final PlanDay day = plan.days[_day];
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                ScreenHeader(
                  title: 'خطة الأكل',
                  subtitle:
                      'من أخصائية التغذية ${plan.nutritionist} · آخر تحديث ${plan.updated}',
                  trailing: const PremiumBadge(),
                ),
                DayStrip(
                  labels: <String>[
                    for (final PlanDay d in plan.days) d.label,
                  ],
                  selected: _day,
                  onSelect: (int i) => setState(() => _day = i),
                ),
                const SizedBox(height: AppSpace.md),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                overTarget(day.kcal, plan.targetKcal),
                                style: AppText.h1(t, size: 22),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'سعرة في ${day.label} من هدفك',
                                style: AppText.caption(t, size: 13),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${day.meals.length} وجبات',
                          style: AppText.meta(t, size: 13),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                for (final PlanMeal meal in day.meals)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.sm,
                    ),
                    child: SurfaceCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(meal.slot,
                                    style: AppText.label(t, size: 14)),
                                const SizedBox(height: 2),
                                Text('${meal.kcal} سعرة',
                                    style: AppText.meta(t, size: 13)),
                                const SizedBox(height: 6),
                                if (meal.hasItems) ...<Widget>[
                                  const SizedBox(height: 2),
                                  Text(
                                    meal.items
                                        .map((PlanItem i) =>
                                            '${i.name} ${plainFigure(i.grams)} جرام')
                                        .join(' · '),
                                    style: AppText.caption(t, size: 13)
                                        .copyWith(color: t.textMuted),
                                  ),
                                ],
                                Text(meal.name,
                                    style: AppText.body(t, size: 13.5)),
                                if (meal.note != null) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    meal.note!,
                                    style: AppText.caption(t, size: 13),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.sm,
                    AppSpace.lg,
                    AppSpace.xxl,
                  ),
                  child: Text(
                    'الخطة بتتكتب لك على مقياسك وهدفك، وبتتحدّث كل أسبوع بعد القياسات.',
                    style: AppText.meta(t, size: 13),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

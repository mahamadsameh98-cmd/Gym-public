import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/nutrition.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/progress.dart';
import '../../data/entitlements/entitlements.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The numbers behind the day: calories against target, each macro against its
/// share, and what every logged meal contributed.
class MacroTrackingScreen extends StatefulWidget {
  const MacroTrackingScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MacroTrackingScreen> createState() => _MacroTrackingScreenState();
}

class _MacroTrackingScreenState extends State<MacroTrackingScreen> {
  late Future<NutritionDay> _day = widget.api.nutritionDay();

  @override
  Widget build(BuildContext context) {
    // Part of the tracking layer, which is premium: the screen still renders,
    // marked, and says what premium adds instead of disappearing.
    return EntitlementGate(
      api: widget.api,
      feature: Feature.calories,
      builder: (BuildContext _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<NutritionDay>(
          future: _day,
          builder: (BuildContext context, AsyncSnapshot<NutritionDay> snap) {
            final NutritionDay? day = snap.data;
            if (day == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _day = widget.api.nutritionDay();
                }),
              );
            }
            final List<MealEntry> done =
                day.meals.where((MealEntry m) => m.done).toList();
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                const ScreenHeader(
                  premium: true,
                  title: 'السعرات والماكروز',
                  subtitle: 'تفاصيل النهاردة',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.all(AppSpace.xl),
                    child: Row(
                      children: <Widget>[
                        ProgressRing(
                          value: day.kcalProgress,
                          size: 96,
                          stroke: 9,
                          label: '${(day.kcalProgress * 100).round()}%',
                        ),
                        const SizedBox(width: AppSpace.xl),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                overTarget(day.kcalEaten, day.kcalTarget),
                                style: AppText.h1(t, size: 24),
                              ),
                              const SizedBox(height: 2),
                              Text('سعرة النهاردة',
                                  style: AppText.caption(t, size: 13)),
                              const SizedBox(height: AppSpace.sm),
                              Text(
                                'فاضل ${day.kcalLeft} سعرة',
                                style: AppText.caption(t, size: 13).copyWith(
                                  color: t.action,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SectionHeader(title: 'الماكروز'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        // Without a target there is nothing to be «من» it: the
                        // bar would sit at zero and «فاضل 0 جرام» would say he
                        // has nothing left when he has eaten nothing yet.
                        if (day.hasMacroTargets)
                          for (final MacroTarget m in day.macros)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpace.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Text(m.label,
                                          style: AppText.label(t, size: 13.5)),
                                      const Spacer(),
                                      Text(
                                        overTarget(m.value, m.target, m.unit),
                                        style: AppText.caption(t, size: 13)
                                            .copyWith(color: t.text),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ProgressBar(value: m.progress, height: 7),
                                  const SizedBox(height: 4),
                                  Text(
                                    'فاضل ${m.remaining.round()} ${m.unit}',
                                    style: AppText.caption(t, size: 13),
                                  ),
                                ],
                              ),
                            )
                        else ...<Widget>[
                          for (final MacroTarget m in day.macros)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpace.sm),
                              child: Row(
                                children: <Widget>[
                                  Text(m.label,
                                      style: AppText.label(t, size: 13.5)),
                                  const Spacer(),
                                  Text(
                                    '${m.value.round()} ${m.unit}',
                                    key: Key('tracking-macro-total-${m.label}'),
                                    style: AppText.caption(t, size: 13)
                                        .copyWith(color: t.text),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              'مفيش هدف ماكروز لسه، فمفيش حاجة تقارن بيها. هدفك '
                              'بيتحدد من خطة أخصائي أو من إجاباتك في الأسئلة.',
                              key: const Key('tracking-macros-no-target'),
                              style: AppText.caption(t, size: 13),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                    title: 'من الوجبات',
                    meta: countLabel(done.length, 'وجبات', 'وجبة', 'وجبتين')),
                if (done.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.xl,
                    ),
                    child: Text(
                      'مفيش وجبة متسجلة النهاردة لسه.',
                      style: AppText.caption(t, size: 13),
                    ),
                  )
                else
                  ...done.map(
                    (MealEntry meal) => Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.sm,
                      ),
                      child: Row(
                        children: <Widget>[
                          GymIcon(GymIcons.check,
                              size: 14, color: t.action, strokeWidth: 2.4),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: Text(meal.name,
                                style: AppText.body(t, size: 13.5)),
                          ),
                          Text(
                            '${meal.kcal} سعرة',
                            style: AppText.caption(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }
}

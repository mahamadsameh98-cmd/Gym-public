import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/sync/sync_scope.dart';
import '../../models/coach.dart';
import '../coaches/coaches_screen.dart';
import '../../models/nutrition.dart';
import '../../models/nutrition_plan.dart';
import '../../util/format.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/progress.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../food/food_search_screen.dart';
import '../food/meal_plan_screen.dart';
import 'food_log_screen.dart';
import 'macro_tracking_screen.dart';
import 'meal_plans_screen.dart';

/// "التغذية": the day's calories, the three macros, and the meals logged so
/// far. Ticking a meal goes through the data layer, so the numbers move.
class NutritionDashboardScreen extends StatefulWidget {
  const NutritionDashboardScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<NutritionDashboardScreen> createState() =>
      _NutritionDashboardScreenState();
}

class _NutritionDashboardScreenState extends State<NutritionDashboardScreen> {
  late Future<NutritionDay> _day = widget.api.nutritionDay();

  Future<void> _pickGoal(GoalType type) async {
    final NutritionDay next = await widget.api.setNutritionGoal(type);
    if (!mounted) {
      return;
    }
    setState(() => _day = Future<NutritionDay>.value(next));
  }

  Future<void> _toggle(MealEntry meal) async {
    final NutritionDay next = await widget.api.setMealDone(
      mealId: meal.id,
      done: !meal.done,
    );
    if (mounted) {
      SyncScope.maybeOf(context)?.markChanged('meals', meal.id);
    }
    if (!mounted) {
      return;
    }
    setState(() => _day = Future<NutritionDay>.value(next));
  }

  @override
  Widget build(BuildContext context) {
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
            return ListView(
              // The bar under the list is a Scaffold slot, so the body ends
              // above it — but the last meal still has to be able to scroll
              // clear of the edge rather than sit half behind the border.
              padding: const EdgeInsets.only(bottom: 96),
              children: <Widget>[
                // The door says «سعراتي», so the screen it opens says it too.
                const DemoNote(),
                const ScreenHeader(title: 'سعراتي', subtitle: 'النهاردة'),
                // The nutritionist card takes the hero slot: the first thing
                // he sees is the person who writes the plan, at the size the
                // ring used to have.
                _nutritionHero(t),
                _goalCard(t, day),
                const SectionHeader(title: 'الماكروز'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    child: Column(
                      children: <Widget>[
                        // A bar against zero is a number that means nothing.
                        // With no target the rows carry what he actually ate
                        // and nothing to compare it to, and the screen says
                        // why — the sentence and the drawing agree.
                        if (day.hasMacroTargets)
                          for (final MacroTarget m in day.macros)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpace.md),
                              child: _macroRow(t, m),
                            )
                        else ...<Widget>[
                          for (final MacroTarget m in day.macros)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpace.sm),
                              child: _macroTotalRow(t, m),
                            ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              'مفيش هدف ماكروز لسه، فمفيش حاجة تقارن بيها. هدفك '
                              'بيتحدد من خطة أخصائي أو من إجاباتك في الأسئلة.',
                              key: const Key('macros-no-target'),
                              style: AppText.caption(t, size: 13),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // The table the app ships with, and the day it can build from
                // it. Two rows, one per thing the member came here to do.
                const SectionHeader(title: 'جدول الأكل'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: <Widget>[
                        FoodTableRow(
                          icon: GymIcons.search,
                          title: 'بحث الأكل',
                          subtitle: 'بالسعرات لكل 100 جم وبالمقياس اللي بتقيس بيه',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  const FoodSearchScreen(),
                            ),
                          ),
                        ),
                        Divider(height: 1, color: t.border),
                        FoodTableRow(
                          icon: GymIcons.nutrition,
                          title: 'خطة على هدفك',
                          subtitle: 'وجبات بسعرات محسوبة من هدفك اليومي',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  MealPlanScreen(api: widget.api),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  title: 'وجبات النهاردة',
                  meta:
                      '${day.meals.where((MealEntry m) => m.done).length} من ${day.meals.length}',
                  action: 'خطط الأكل',
                  onAction: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) =>
                          MealPlansScreen(api: widget.api),
                    ),
                  ),
                ),
                ...day.meals.map(
                  (MealEntry meal) => Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(AppSpace.md + 2),
                      onTap: () => _toggle(meal),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: meal.done ? t.action : Colors.transparent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: meal.done ? t.action : t.borderStrong,
                                width: 1.4,
                              ),
                            ),
                            child: meal.done
                                ? const Center(
                                    child: GymIcon(
                                      GymIcons.check,
                                      size: 12,
                                      color: Colors.white,
                                      strokeWidth: 2.6,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(meal.name,
                                    style: AppText.label(t, size: 14.5)),
                                const SizedBox(height: 2),
                                Text(
                                  '${meal.slot} · ${meal.kcal} سعرة · ${meal.protein} جرام بروتين',
                                  style: AppText.caption(t, size: 13),
                                ),
                                // What the meal is made of, in grams, when
                                // the plan wrote it that way.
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
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: FutureBuilder<NutritionDay>(
        future: _day,
        builder: (BuildContext context, AsyncSnapshot<NutritionDay> snap) {
          final NutritionDay? day = snap.data;
          return Container(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.lg,
              AppSpace.md,
              AppSpace.lg,
              AppSpace.lg,
            ),
            decoration: BoxDecoration(
              color: t.background,
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppButton(
                    label: 'تفاصيل السعرات',
                    tone: AppButtonTone.outline,
                    onPressed: day == null
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (BuildContext context) =>
                                    MacroTrackingScreen(api: widget.api),
                              ),
                            ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  // The member's own log of what he ate. It existed and
                  // nothing in the app opened it.
                  AppButton(
                    key: const Key('nutrition-food-log'),
                    label: 'سجل الأكل',
                    tone: AppButtonTone.outline,
                    arrow: false,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            FoodLogScreen(api: widget.api),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// The nutritionist card, in the hero slot.
  ///
  /// One tap opens the nutritionists, who are browsable and filterable the way
  /// the gyms are, and each of them opens his own profile. The subscribe button
  /// goes to the same list: a member who wants a plan starts by choosing the
  /// person who will write it, and there is nothing to buy before that choice.
  Widget _nutritionHero(AppTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        0,
      ),
      child: SurfaceCard(
        gradient: true,
        onTap: _openNutritionists,
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.action.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Center(
                // On the hero gradient the icon and the words are white: the
                // theme's text colours are for cards, not for this surface.
                child: GymIcon(GymIcons.nutrition, size: 22, color: t.accent),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'تواصل مع أخصائي تغذية',
                    style: AppText.title(t, size: 16)
                        .copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'خطة مكتوبة ليك، والسعرات بتتحسب منها.',
                    style: AppText.caption(t, size: 13)
                        .copyWith(color: t.onBannerMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            AppButton(
              key: const Key('nutrition-subscribe'),
              label: 'اشترك',
              tone: AppButtonTone.primary,
              arrow: false,
              expand: false,
              onPressed: _openNutritionists,
            ),
          ],
        ),
      ),
    );
  }

  void _openNutritionists() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => CoachesScreen(
          api: widget.api,
          startAt: CoachSpecialty.nutritionist,
        ),
      ),
    );
  }

  /// Where the day's number comes from. While a nutritionist's plan is
  /// running, that plan is the number: the member's own goal is the fallback
  /// for when there is no plan, and it is never printed as if it were the
  /// target the day is counted against.
  Widget _goalCard(AppTokens t, NutritionDay day) {
    return SurfaceCard(
      margin: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            day.hasPlan ? 'خطة أخصائي التغذية' : 'هدفك',
            style: AppText.title(t, size: 16),
          ),
          // What the ring used to say, on one line: the target first, then what
          // is eaten out of it and what is left. Nothing that was visible
          // before is gone, and the title keeps a line of its own at 360.
          const SizedBox(height: 4),
          Text(
            '${ltr('${day.kcalTarget}')} سعرة · '
            'اتاكل ${ltr('${day.kcalEaten}')} · '
            'فاضل ${ltr('${day.kcalLeft}')} · '
            '${ltr('${(day.kcalProgress * 100).round()}')}%',
            style: AppText.meta(t, size: 13).copyWith(color: t.action),
          ),
          if (day.complete) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'خلصت خطة النهاردة. اللي فوق هو هدف اليوم بالظبط.',
              style: AppText.meta(t, size: 13).copyWith(color: t.action),
            ),
          ],
          if (day.hasPlan) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            // The subject is named, not a pronoun pointing at a name the
            // card no longer prints: «هي اللي بتحسب» read as a sentence with a
            // word missing once the owner's name stopped being shown.
            Text(
              'اللي بيتحسب هو خطة الأخصائي. '
              'هدفك الشخصي (${day.goal.target} سعرة) مش شغال طول ما الخطة ماشية.',
              style: AppText.meta(t, size: 13),
            ),
          ] else ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final GoalType g in GoalType.values)
                  GestureDetector(
                    onTap: () => _pickGoal(g),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: day.goal.type == g ? t.tint : t.surfaceAlt,
                        borderRadius: AppRadius.pillAll,
                        border: Border.all(
                          color: day.goal.type == g ? t.action : t.border,
                        ),
                      ),
                      child: Text(
                        g.label,
                        style: TextStyle(
                          color: day.goal.type == g ? t.action : t.text,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpace.md),
          if (!day.hasPlan)
            for (final String line in day.goal.working)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(line, style: AppText.meta(t, size: 13)),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  /// One macro with no target: what he ate, in grams, and nothing else.
  Widget _macroTotalRow(AppTokens t, MacroTarget m) {
    return Row(
      children: <Widget>[
        Text(m.label, style: AppText.caption(t, size: 13)),
        const Spacer(),
        Text(
          '${m.value.round()} ${m.unit}',
          key: Key('macro-total-${m.label}'),
          style: AppText.caption(t, size: 13).copyWith(
            color: t.text,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _macroRow(AppTokens t, MacroTarget m) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(m.label, style: AppText.caption(t, size: 13)),
            const Spacer(),
            Text(
              overTarget(m.value, m.target, m.unit),
              style: AppText.caption(t, size: 13).copyWith(
                color: t.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ProgressBar(value: m.progress, height: 6),
      ],
    );
  }
}

/// One door into the food table. The same row twice, so the two ways in read
/// as one block instead of two unrelated buttons.
class FoodTableRow extends StatelessWidget {
  const FoodTableRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final GymIconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Row(
          children: <Widget>[
            GymIcon(icon, size: 20, color: t.action),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: AppText.label(t)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppText.caption(t, size: 12)),
                ],
              ),
            ),
            GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
          ],
        ),
      ),
    );
  }
}

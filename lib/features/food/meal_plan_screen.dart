import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import '../../data/api_client.dart';
import '../nutrition/nutrition_follow_up_screen.dart';
import 'food_catalog.dart';
import 'food_exclusions.dart';
import 'food_search_screen.dart';
import 'health_gate.dart';
import 'meal_plan.dart';

/// A day of meals on a calorie target, built from the table.
///
/// The member picks his goal and his target, and the screen shows what the day
/// actually adds up to. When the table cannot fill the target, the screen says
/// how much is missing instead of printing the target as if it were met.
class MealPlanScreen extends StatefulWidget {
  const MealPlanScreen({
    super.key,
    this.catalog,
    this.exclusions,
    this.api,
    this.conditions,
    this.initialGoal = PlanGoal.keep,
  });

  final Future<FoodCatalog>? catalog;
  final FoodExclusionStore? exclusions;

  /// Used to read the member's recorded conditions, and to open the
  /// specialist's screen when there are any.
  final ApiClient? api;

  /// Injected by tests; the app reads the intake through [api].
  final Future<List<String>>? conditions;
  final PlanGoal initialGoal;

  @override
  State<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends State<MealPlanScreen> {
  late final Future<FoodCatalog> _catalog =
      widget.catalog ?? FoodCatalog.load();
  late final FoodExclusionStore _store =
      widget.exclusions ?? PrefsFoodExclusionStore();
  late PlanGoal _goal = widget.initialGoal;
  late int _target = _goal.targets[1];
  Set<String> _excluded = <String>{};
  List<String> _conditions = const <String>[];
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Set<String> ids = await _store.read();
    final ApiClient? api = widget.api;
    final List<String> conditions = await (widget.conditions ??
        (api == null
            ? Future<List<String>>.value(const <String>[])
            : loadRecordedConditions(api)));
    if (mounted) {
      setState(() {
        _excluded = ids;
        _conditions = conditions;
        _ready = true;
      });
    }
  }

  void _pickGoal(PlanGoal goal) {
    setState(() {
      _goal = goal;
      _target = goal.targets[1];
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<FoodCatalog>(
          future: _catalog,
          builder: (BuildContext context, AsyncSnapshot<FoodCatalog> snap) {
            final FoodCatalog? catalog = snap.data;
            if (catalog == null || !_ready) {
              return const Center(child: CircularProgressIndicator());
            }
            // A condition on the intake is the end of the automatic plan. The
            // table cannot answer for a body it does not know, so the screen
            // says that instead of printing a day that looks authoritative.
            if (needsSpecialist(_conditions)) {
              return _blocked(t);
            }
            final MealPlan plan = buildMealPlan(
              items: catalog.items,
              goal: _goal,
              targetKcal: _target,
              excluded: _excluded,
            );
            return ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: <Widget>[
                ScreenHeader(
                  title: 'خطة على هدفك',
                  subtitle: '${arabicDigits(_target)} سعرة في اليوم',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Wrap(
                    spacing: AppSpace.sm,
                    children: <Widget>[
                      for (final PlanGoal goal in PlanGoal.values)
                        _pill(
                          t,
                          goal.label,
                          _goal == goal,
                          () => _pickGoal(goal),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                SectionHeader(
                  title: 'هدف السعرات',
                  meta: '${arabicDigits(_target)}',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: <Widget>[
                      for (final int kcal in _goal.targets)
                        _pill(
                          t,
                          '${arabicDigits(kcal)} سعرة',
                          _target == kcal,
                          () => setState(() => _target = kcal),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                for (final PlanMeal meal in plan.meals)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: _mealCard(t, meal),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: _totalCard(t, plan),
                ),
                const SizedBox(height: AppSpace.md),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: AppButton(
                    label: 'اختار أكل تستبعده',
                    tone: AppButtonTone.ghost,
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) => FoodSearchScreen(
                            catalog: _catalog,
                            exclusions: _store,
                          ),
                        ),
                      );
                      final Set<String> ids = await _store.read();
                      if (mounted) {
                        setState(() => _excluded = ids);
                      }
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _blocked(AppTokens t) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: <Widget>[
        const ScreenHeader(
          title: 'خطة على هدفك',
          subtitle: 'بتتحدد مع أخصائي تغذية',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: SurfaceCard(
            padding: const EdgeInsets.all(AppSpace.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'الخطة التلقائية مش متاحة لحالتك',
                  key: const Key('plan-blocked-title'),
                  style: AppText.label(t),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  'عندك حالة صحية مسجّلة في استمارة التغذية، والخطة دي مش مناسبة '
                  'لحالتك: هي حساب من جدول أكل، والجدول ما يعرفش السكر ولا الضغط '
                  'ولا الكلى ولا أي حالة تانية. الخطة بتتحدد مع أخصائي تغذية.',
                  key: const Key('plan-blocked-body'),
                  style: AppText.body(t, size: 14).copyWith(color: t.textMuted),
                ),
                const SizedBox(height: AppSpace.md),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: <Widget>[
                    for (final String condition in _conditions)
                      Tag(label: condition, tone: TagTone.danger),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                if (widget.api != null)
                  AppButton(
                    label: 'كلّم أخصائي تغذية',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            NutritionFollowUpScreen(api: widget.api!),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpace.sm),
                AppButton(
                  label: 'بحث الأكل شغال عادي',
                  tone: AppButtonTone.ghost,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => FoodSearchScreen(
                        catalog: _catalog,
                        exclusions: _store,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: Text(
            'جدول الأكل والبحث بيفضلوا شغالين: تشوف سعرات أي صنف من غير ما '
            'تاخد خطة.',
            style: AppText.caption(t, size: 12),
          ),
        ),
      ],
    );
  }

  /// The app's own pill, not the platform chip: the chip takes the accent
  /// colour for its selected state, and gold is reserved for what is premium.
  /// A choice is an action, so it wears the action colour like every other one.
  Widget _pill(AppTokens t, String label, bool on, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.sm,
        ),
        decoration: BoxDecoration(
          color: on ? t.actionSoft : t.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? t.action : t.border),
        ),
        child: Text(
          label,
          style: AppText.caption(t, size: 14).copyWith(
            color: on ? t.text : t.textMuted,
            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  Widget _mealCard(AppTokens t, PlanMeal meal) {
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(meal.name, style: AppText.label(t)),
              const Spacer(),
              Text(
                ltr('${plainFigure(meal.kcal)} من ${plainFigure(meal.target)} سعرة'),
                style: AppText.caption(t, size: 12),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (meal.lines.isEmpty)
            Text(
              'مفيش صنف مناسب لده في الجدول. جرّب هدف أعلى أو ارجع أكل استبعدته.',
              style: AppText.caption(t, size: 12),
            )
          else
            for (final PlanLine line in meal.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${line.item.name} · ${line.measure.label} '
                        '${plainFigure(line.grams)} جم',
                        style: AppText.body(t, size: 14),
                      ),
                    ),
                    Text(
                      ltr('${plainFigure(line.kcal)}'),
                      style: AppText.caption(t, size: 13),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Widget _totalCard(AppTokens t, MealPlan plan) {
    final bool close = plan.isClose;
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      highlighted: close,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('إجمالي اليوم', style: AppText.label(t)),
              const Spacer(),
              Text(
                ltr('${plainFigure(plan.kcal)} سعرة'),
                style: AppText.label(t).copyWith(color: t.action),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ltr('بروتين ${plainFigure(plan.protein)} جم'),
            style: AppText.caption(t, size: 12),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            close
                ? 'الخطة قريبة من هدفك: الفرق ${plainFigure(plan.shortfall.abs())} سعرة.'
                : plan.shortfall > 0
                    ? 'الجدول ملا ${plainFigure(plan.kcal)} سعرة بس، ناقص '
                        '${plainFigure(plan.shortfall)} سعرة على هدفك.'
                    : 'الخطة زادت ${plainFigure(-plan.shortfall)} سعرة على هدفك.',
            style: AppText.caption(t, size: 12),
          ),
          if (plan.excludedCount > 0) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Tag(
              label: 'مستبعد ${arabicDigits(plan.excludedCount)} صنف',
              icon: GymIcon(GymIcons.filter, size: 14, color: t.textMuted),
            ),
          ],
          const SizedBox(height: AppSpace.sm),
          Text(
            'الخطة حساب من الجدول، مش وصفة طبية. لو عندك حالة صحية، الأخصائي '
            'هو اللي يظبطها.',
            style: AppText.caption(t, size: 12),
          ),
        ],
      ),
    );
  }
}

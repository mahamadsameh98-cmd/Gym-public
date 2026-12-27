import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/nutrition.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The meal plans on offer. The premium plan carries the gradient; the rest are
/// cards with a quiet action.
class MealPlansScreen extends StatefulWidget {
  const MealPlansScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MealPlansScreen> createState() => _MealPlansScreenState();
}

class _MealPlansScreenState extends State<MealPlansScreen> {
  late Future<List<MealPlan>> _plans = widget.api.mealPlans();
  final Set<String> _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<MealPlan>>(
          future: _plans,
          builder: (BuildContext context, AsyncSnapshot<List<MealPlan>> snap) {
            final List<MealPlan>? plans = snap.data;
            if (plans == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _plans = widget.api.mealPlans();
                }),
              );
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                const ScreenHeader(
                  title: 'خطط الأكل',
                  subtitle: 'أسبوع كامل جاهز',
                ),
                // The buying step for meal plans does not exist yet. The
                // buttons say so by being disabled rather than looking ready
                // and doing nothing when a member taps them.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: Text(
                    'الاشتراك في خطط الأكل لسه مش متاح في النسخة دي.',
                    style: AppText.meta(t, size: 13),
                  ),
                ),
                ...plans.map(
                  (MealPlan plan) => Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: plan.premium
                        ? _premiumCard(t, plan)
                        : _planCard(t, plan),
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

  Widget _premiumCard(AppTokens t, MealPlan plan) {
    return SurfaceCard(
      gradient: true,
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const GymIcon(
                GymIcons.star,
                size: 16,
                color: Colors.white,
                filled: true,
              ),
              const SizedBox(width: 6),
              Text(
                'خطة مميزة',
                style: AppText.overline(t).copyWith(color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            plan.name,
            style: AppText.h1(t, size: 24).copyWith(color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            '${plan.kcal} سعرة في اليوم · ${countLabel(plan.days, 'أيام', 'يوم', 'يومين')}',
            style: AppText.caption(t, size: 13).copyWith(
              color: t.onBannerMuted,
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            plan.note,
            style: AppText.body(t, size: 13).copyWith(color: Colors.white),
          ),
          GestureDetector(
            onTap: () => setState(() {
              if (!_open.remove(plan.id)) {
                _open.add(plan.id);
              }
            }),
            child: Text(
              _open.contains(plan.id) ? 'اقفل الحساب' : 'إزاي الحساب؟',
              style: TextStyle(
                color: t.onBannerMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: t.onBannerMuted,
              ),
            ),
          ),
          if (_open.contains(plan.id)) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: AppRadius.smAll,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final String line in plan.splitLines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        line,
                        style: AppText.caption(t, size: 13).copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${egp(plan.price)} لـ${countLabel(plan.days, 'أيام', 'يوم', 'يومين')}',
                  style: AppText.button(t, size: 15).copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              AppButton(
                label: 'اشترك',
                expand: false,
                height: 42,
                onPressed: null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _planCard(AppTokens t, MealPlan plan) {
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(plan.name, style: AppText.h2(t, size: 17))),
              Tag(label: '${plan.kcal} سعرة', tone: TagTone.action),
            ],
          ),
          const SizedBox(height: 6),
          Text(plan.note, style: AppText.caption(t, size: 13)),
          const SizedBox(height: AppSpace.sm),
          GestureDetector(
            onTap: () => setState(() {
              if (!_open.remove(plan.id)) {
                _open.add(plan.id);
              }
            }),
            child: Text(
              _open.contains(plan.id) ? 'اقفل الحساب' : 'إزاي الحساب؟',
              style: TextStyle(
                color: t.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: t.textMuted,
              ),
            ),
          ),
          if (_open.contains(plan.id)) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Container(
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: AppRadius.smAll,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final String line in plan.splitLines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(line, style: AppText.meta(t, size: 13)),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${egp(plan.price)} لـ${countLabel(plan.days, 'أيام', 'يوم', 'يومين')}',
                  style: AppText.label(t, size: 14),
                ),
              ),
              const SizedBox(width: 10),
              AppButton(
                label: 'اختار',
                tone: AppButtonTone.outline,
                expand: false,
                height: 40,
                arrow: false,
                onPressed: null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

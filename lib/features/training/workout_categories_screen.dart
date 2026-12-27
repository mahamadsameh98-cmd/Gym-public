import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../coaches/coaches_screen.dart';
import '../../models/training.dart';
import '../../models/wger_exercise.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/progress.dart';
import '../../data/entitlements/entitlements.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'workout_detail_screen.dart';
import 'workout_history_screen.dart';
import 'exercise_library_screen.dart';

/// "التمارين": today's session, the streak, and the categories the programme is
/// built from. The hero carries the primary gradient; the rest is cards.
class WorkoutCategoriesScreen extends StatefulWidget {
  const WorkoutCategoriesScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<WorkoutCategoriesScreen> createState() =>
      _WorkoutCategoriesScreenState();
}

class _WorkoutCategoriesScreenState extends State<WorkoutCategoriesScreen> {
  late Future<TrainingFeed> _feed = widget.api.trainingFeed();

  Future<void> _openWorkout(Workout workout) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            WorkoutDetailScreen(api: widget.api, workoutId: workout.id),
      ),
    );
    if (mounted)
      setState(() {
        _feed = widget.api.trainingFeed();
      });
  }

  @override
  Widget build(BuildContext context) {
    // Part of the tracking layer, which is premium: the screen still renders,
    // marked, and says what premium adds instead of disappearing.
    return EntitlementGate(
      api: widget.api,
      feature: Feature.trainingPlan,
      builder: (BuildContext _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<TrainingFeed>(
          future: _feed,
          builder: (BuildContext context, AsyncSnapshot<TrainingFeed> snap) {
            final TrainingFeed? feed = snap.data;
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Column(
                  children: <Widget>[
                    const ScreenHeader(title: 'التمارين'),
                    const Spacer(),
                    const Text('مش قادرين نجيب التمارين دلوقتي.'),
                    const SizedBox(height: AppSpace.md),
                    AppButton(
                        label: 'جرّب تاني',
                        onPressed: () => setState(() {
                              _feed = widget.api.trainingFeed();
                            })),
                    const Spacer(),
                  ],
                ),
              );
            }
            if (feed == null) {
              return Center(
                child: CircularProgressIndicator(color: t.action),
              );
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(
                  premium: true,
                  title: 'التمارين',
                  subtitle: 'برنامجك الأسبوعي',
                ),
                _hero(t, feed),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: AppButton(
                        label: 'سجل التمارين',
                        tone: AppButtonTone.outline,
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) =>
                                    WorkoutHistoryScreen(api: widget.api))))),
                // One door, one label: the card carries the name and the count,
                // and there is no second header saying the same thing above it.
                const SizedBox(height: AppSpace.xxl),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const ExerciseLibraryScreen())),
                    child: Row(children: <Widget>[
                      Expanded(
                        child: Text('مكتبة التمارين',
                            style: AppText.label(t)),
                      ),
                      FutureBuilder<List<WgerExercise>>(
                        future: WgerExercise.load(),
                        builder: (BuildContext _, AsyncSnapshot<List<WgerExercise>> snap) {
                          final int? n = snap.data?.length;
                          return Text(
                            n == null
                                ? ''
                                : '· ${arabicDigits(n)} تمرين',
                            style: AppText.caption(t, size: 13),
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                      GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
                    ]),
                  ),
                ),
                if (feed.timedWorkouts.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpace.xxl),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: Text('تمارين بالوقت', style: AppText.title(t, size: 16)),
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: Text(
                      'دايرة بتعدّ لك الثواني، لكل مجموعة عضلات.',
                      style: AppText.caption(t, size: 13),
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  for (final Workout w in feed.timedWorkouts)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                      child: SurfaceCard(
                        key: Key('timed-${w.id}'),
                        onTap: () => _openWorkout(w),
                        child: Row(
                          children: <Widget>[
                            GymIcon(GymIcons.clock, size: 20, color: t.action),
                            const SizedBox(width: AppSpace.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(w.title,
                                      style: AppText.label(t, size: 14)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${arabicDigits(w.exercises.length)} تمارين · ${arabicDigits(w.minutes)} دقيقة',
                                    style: AppText.caption(t, size: 13),
                                  ),
                                ],
                              ),
                            ),
                            GymIcon(GymIcons.chevron,
                                size: 16, color: t.textFaint),
                          ],
                        ),
                      ),
                    ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.md,
                    AppSpace.lg,
                    0,
                  ),
                  child: SurfaceCard(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            CoachesScreen(api: widget.api),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        GymIcon(GymIcons.person, size: 20, color: t.action),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'المدربين',
                                style: AppText.label(t, size: 14),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'كلهم متحققين من شهاداتهم',
                                style: AppText.caption(t, size: 13),
                              ),
                            ],
                          ),
                        ),
                        GymIcon(GymIcons.chevron, size: 16, color: t.textFaint),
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

  Widget _hero(AppTokens t, TrainingFeed feed) {
    final Workout today = feed.today;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.sm,
      ),
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('تمرين النهارده', style: AppText.overline(t)),
          const SizedBox(height: AppSpace.sm),
          Text(
            today.title,
            style: AppText.h1(t, size: 26).copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpace.md),
          // The three chips that stood here said 45 minutes, 520 calories and
          // «متوسط». They were literals on the seeded workout, not measurements
          // of anything he did, and they are gone rather than replaced with
          // another guess. They come back when a real plan feeds this card, and
          // then they are computed from the session's own exercises.
          const SizedBox(height: AppSpace.xl),
          Row(
            children: <Widget>[
              ProgressRing(
                value: today.progress,
                size: 64,
                stroke: 6,
                label: '${(today.progress * 100).round()}%',
                color: Colors.white,
                track: Colors.white.withValues(alpha: 0.18),
                cap: t.accent,
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${today.doneSets} من ${today.totalSets} مجموعة',
                      style: AppText.button(t, size: 14).copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // The fraction is isolated: "3/5" in an Arabic line was
                      // drawn as "5/3", which reads as a broken target.
                      'سلسلة ${countLabel(feed.streakDays, 'أيام', 'يوم', 'يومين')} · ${overTarget(feed.weekDone, feed.weekTarget)} الأسبوع ده',
                      style: AppText.caption(t, size: 13).copyWith(
                        color: t.onBannerMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          AppButton(
            label: 'ابدأ التمرين',
            height: 48,
            onPressed: () => _openWorkout(today),
          ),
        ],
      ),
    );
  }

}

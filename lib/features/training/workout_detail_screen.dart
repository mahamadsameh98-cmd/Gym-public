import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/training.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/surface_card.dart';
import 'exercise_tracking_screen.dart';
import 'workout_player_screen.dart';

/// One workout: what it is, how long it takes, and every movement in it.
class WorkoutDetailScreen extends StatefulWidget {
  const WorkoutDetailScreen({
    super.key,
    required this.api,
    required this.workoutId,
  });

  final ApiClient api;
  final String workoutId;

  @override
  State<WorkoutDetailScreen> createState() => _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends State<WorkoutDetailScreen> {
  late Future<Workout> _workout = widget.api.workout(widget.workoutId);

  Future<void> _start(Workout workout) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            ExerciseTrackingScreen(api: widget.api, workout: workout),
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _workout = widget.api.workout(widget.workoutId);
    });
  }

  Future<void> _openPlayer(Workout workout) async {
    final member = await widget.api.currentMember();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => WorkoutPlayerScreen(
          api: widget.api, workout: workout, memberId: member.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<Workout>(
          future: _workout,
          builder: (BuildContext context, AsyncSnapshot<Workout> snap) {
            final Workout? workout = snap.data;
            if (workout == null) {
              return Center(
                child: CircularProgressIndicator(color: t.action),
              );
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(title: 'تفاصيل التمرين'),
                _hero(t, workout),
                Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                    child: AppButton(
                        label: 'ابدأ تمرين موقّت',
                        tone: AppButtonTone.outline,
                        onPressed: () => _openPlayer(workout))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.lg,
                    AppSpace.lg,
                    0,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.clock,
                          value: '${workout.minutes}',
                          label: 'دقيقة',
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.dumbbell,
                          value: '${workout.exercises.length}',
                          label: workout.exercises.length >= 3 &&
                                  workout.exercises.length <= 10
                              ? 'تمارين'
                              : 'تمرين',
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.flame,
                          value: '${workout.kcal}',
                          label: 'سعرة',
                          accent: true,
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'التمارين'),
                ...workout.exercises.map(
                  (Exercise e) => Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(AppSpace.md + 2),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: e.isDone ? t.actionSoft : t.surface,
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: Center(
                              child: GymIcon(
                                e.isDone ? GymIcons.check : GymIcons.dumbbell,
                                size: 18,
                                color: e.isDone
                                    ? (t.isDark
                                        ? const Color(0xFF6FD3A8)
                                        : t.action)
                                    : t.textMuted,
                                strokeWidth: e.isDone ? 2.4 : 1.7,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(e.name, style: AppText.label(t, size: 15)),
                                const SizedBox(height: 2),
                                Text(
                                  '${e.sets} × ${e.reps} · راحة ${e.restSeconds} ث',
                                  style: AppText.caption(t, size: 13),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${e.doneSets} من ${e.sets}',
                            style: AppText.caption(t, size: 13).copyWith(
                              color: e.isDone ? t.action : t.textMuted,
                              fontWeight: FontWeight.w600,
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
      bottomNavigationBar: FutureBuilder<Workout>(
        future: _workout,
        builder: (BuildContext context, AsyncSnapshot<Workout> snap) {
          final Workout? workout = snap.data;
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
              child: AppButton(
                label: workout == null
                    ? 'ابدأ التمرين'
                    : workout.doneSets == 0
                        ? 'ابدأ التمرين'
                        : 'كمّل التمرين',
                onPressed: workout == null ? null : () => _start(workout),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _hero(AppTokens t, Workout workout) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('تمرين', style: AppText.overline(t)),
          const SizedBox(height: AppSpace.sm),
          Text(
            workout.title,
            style: AppText.h1(t, size: 26).copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            '${workout.level} · ${workout.exercises.length} تمارين · ${workout.totalSets} مجموعة',
            style: AppText.caption(t, size: 13).copyWith(
              color: t.onBannerMuted,
            ),
          ),
        ],
      ),
    );
  }
}

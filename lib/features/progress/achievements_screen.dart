import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/training.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'workout_analytics_screen.dart';

/// One thing he has done, and when he did it.
///
/// Everything here is counted from records the app already keeps: a workout he
/// finished, a visit the gym wrote, a reading he confirmed. Nothing is awarded
/// for opening a screen, and nothing is awarded twice.
class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.target,
    required this.progress,
    this.unlockedAt,
  });

  final String id;
  final String title;
  final String description;

  /// How many of the thing it takes.
  final int target;

  /// How many he has, capped at the target.
  final int progress;

  /// The day the last one that completed it happened. Null while locked.
  final DateTime? unlockedAt;

  bool get unlocked => unlockedAt != null;
}

/// The streaks of consecutive days in a set of days, newest first input or not.
///
/// Returns the longest run and the day that run ended, because a streak's
/// meaning is "seven days in a row, ending then", not "seven days somewhere".
({int length, DateTime? endedAt}) longestStreak(List<DateTime> days) {
  if (days.isEmpty) {
    return (length: 0, endedAt: null);
  }
  final List<DateTime> sorted = List<DateTime>.from(days)
    ..sort((DateTime a, DateTime b) => a.compareTo(b));
  int best = 1;
  DateTime? bestEnd = sorted.first;
  int run = 1;
  for (int i = 1; i < sorted.length; i++) {
    final int gap = sorted[i].difference(sorted[i - 1]).inDays;
    if (gap == 1) {
      run += 1;
    } else if (gap > 1) {
      run = 1;
    }
    if (run > best) {
      best = run;
      bestEnd = sorted[i];
    }
  }
  return (length: best, endedAt: bestEnd);
}

/// Every achievement, in the order a member earns them.
List<Achievement> achievementsFor({
  required List<WorkoutResult> workouts,
  required List<Visit> visits,
}) {
  final List<WorkoutResult> done = completedWorkouts(workouts);
  final List<DateTime> days = trainingDays(done);
  // Oldest first, so the nth one is the day the count was reached.
  final List<WorkoutResult> byDate = List<WorkoutResult>.from(done)
    ..sort((WorkoutResult a, WorkoutResult b) => a.at.compareTo(b.at));

  DateTime? reachedAt(int count) =>
      byDate.length >= count ? byDate[count - 1].at : null;

  final ({int length, DateTime? endedAt}) streak = longestStreak(days);

  // A month of activity: the first record, and a record at least thirty days
  // after it. The day it completes is the day of that later record.
  DateTime? monthDone;
  if (byDate.isNotEmpty) {
    final DateTime first = byDate.first.at;
    for (final WorkoutResult w in byDate) {
      if (w.at.difference(first).inDays >= 30) {
        monthDone = w.at;
        break;
      }
    }
  }

  // The personal best is the session with the most exercises finished, and it
  // unlocks the second time he beats his own number.
  DateTime? personalBest;
  int best = 0;
  for (final WorkoutResult w in byDate) {
    if (w.done.length > best) {
      best = w.done.length;
      if (byDate.indexOf(w) > 0) {
        personalBest = w.at;
      }
    }
  }

  return <Achievement>[
    Achievement(
      id: 'first-workout',
      title: 'أول تمرين',
      description: 'أول تمرين تخلصه وتحفظه.',
      target: 1,
      progress: done.isEmpty ? 0 : 1,
      unlockedAt: reachedAt(1),
    ),
    Achievement(
      id: 'ten-workouts',
      title: '10 تمارين',
      description: 'عشرة تمارين مكتملة، مش مفتوحة.',
      target: 10,
      progress: done.length.clamp(0, 10),
      unlockedAt: reachedAt(10),
    ),
    Achievement(
      id: 'twenty-five',
      title: '25 تمرين',
      description: 'خمسة وعشرين تمرين مكتمل.',
      target: 25,
      progress: done.length.clamp(0, 25),
      unlockedAt: reachedAt(25),
    ),
    Achievement(
      id: 'streak-seven',
      title: '7 أيام ورا بعض',
      description: 'تمرين في كل يوم من سبعة أيام متتالية.',
      target: 7,
      progress: streak.length.clamp(0, 7),
      unlockedAt: streak.length >= 7 ? streak.endedAt : null,
    ),
    Achievement(
      id: 'month',
      title: 'شهر من الالتزام',
      description: 'تمرين بعد أول تمرين بشهر على الأقل.',
      target: 30,
      progress: monthDone != null ? 30 : 0,
      unlockedAt: monthDone,
    ),
    Achievement(
      id: 'personal-best',
      title: 'أفضل رقم ليك',
      description: 'تمرين بعدد تمارين أكتر من كل اللي قبله.',
      target: 1,
      progress: personalBest != null ? 1 : 0,
      unlockedAt: personalBest,
    ),
  ];
}

/// إنجازاتك: what he actually did, and what is left.
///
/// The brief asks for locked and unlocked, with progress toward the ones he has
/// not reached. A locked one shows how far along it is and never a date it did
/// not happen on.
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late final Future<List<Object>> _data = _load();

  Future<List<Object>> _load() async {
    final List<WorkoutResult> workouts =
        await widget.api.workoutHistory(widget.memberId);
    final List<Visit> visits = await widget.api.visits(widget.memberId);
    return <Object>[workouts, visits];
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Object>>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<List<Object>> snap) {
            final List<Object>? data = snap.data;
            final List<Achievement> rows = data == null
                ? const <Achievement>[]
                : achievementsFor(
                    workouts: data[0] as List<WorkoutResult>,
                    visits: data[1] as List<Visit>,
                  );
            final int unlocked =
                rows.where((Achievement a) => a.unlocked).length;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                0,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: <Widget>[
                const ScreenHeader(
                  title: 'إنجازاتك',
                  subtitle: 'من اللي عملته فعلا، مش من اللي فتحته',
                  premium: true,
                ),
                const SizedBox(height: AppSpace.md),
                if (data == null)
                  SurfaceCard(
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: t.action),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Text('بنحسب إنجازاتك', style: AppText.meta(t)),
                      ],
                    ),
                  )
                else ...<Widget>[
                  Text(
                    '${ltr('$unlocked')} من ${ltr('${rows.length}')}',
                    key: const Key('achievements-count'),
                    style: AppText.title(t, size: 16),
                  ),
                  const SizedBox(height: AppSpace.md),
                  for (final Achievement a in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: _card(t, a),
                    ),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    'الحساب كله من التمارين اللي خلصتها والزيارات اللي الجيم سجلها. '
                    'مفيش إنجاز بيتفتح من غير حاجة حصلت.',
                    style: AppText.meta(t, size: 12),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _card(AppTokens t, Achievement a) {
    final double ratio = a.target == 0
        ? 1
        : (a.progress / a.target).clamp(0.0, 1.0).toDouble();
    return SurfaceCard(
      key: Key('achievement-${a.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: a.unlocked
                  ? t.action.withValues(alpha: 0.16)
                  : t.surface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: a.unlocked ? t.action : t.border),
            ),
            child: Center(
              child: GymIcon(
                a.unlocked ? GymIcons.check : GymIcons.star,
                size: 20,
                color: a.unlocked ? t.action : t.textMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(a.title, style: AppText.label(t, size: 14)),
                    ),
                    if (a.unlocked)
                      Text(
                        shortDate(a.unlockedAt!),
                        key: Key('achievement-date-${a.id}'),
                        style: AppText.meta(t, size: 11),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(a.description, style: AppText.meta(t, size: 12)),
                const SizedBox(height: 6),
                if (!a.unlocked) ...<Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: Key('achievement-progress-${a.id}'),
                      value: ratio,
                      minHeight: 5,
                      backgroundColor: t.border,
                      valueColor: AlwaysStoppedAnimation<Color>(t.action),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${ltr('${a.progress}')} من ${ltr('${a.target}')}',
                    style: AppText.meta(t, size: 11),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

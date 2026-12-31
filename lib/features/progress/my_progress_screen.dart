import 'package:flutter/material.dart';

import '../../data/goals/goal_store.dart';
import 'goal_questionnaire_screen.dart';

import '../training/workout_categories_screen.dart';
import '../training/workout_history_screen.dart';

import '../../data/api_client.dart';
import '../../data/member_goal_store.dart';
import '../../models/inbody.dart';
import '../../models/member.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'achievements_screen.dart';
import 'my_exercises_screen.dart';
import 'attendance_history_screen.dart';
import 'workout_analytics_screen.dart';
import 'body_analytics_screen.dart';
import '../../data/inbody/ai_reader.dart';
import '../inbody/inbody_capture_screen.dart';
import '../inbody/inbody_dashboard_screen.dart';
import 'rest_timer_card.dart';
import 'water_card.dart';

/// «تقدّمي»: everything that is his, in the order he asked for.
///
/// The InBody flow is the first thing on the screen because a reading is what
/// everything below it is counted from; the visits figure is this month, not a
/// week, and any other period sits beside it as a caption rather than as the
/// headline. The two blocks under it are his goals and what the readings add up
/// to, and both open the full InBody dashboard rather than repeating it.
///
/// Every figure here comes from a record: the visits from the visit list, the
/// numbers from the readings, the targets from his goal. Nothing is written by
/// hand, so a new reading moves the whole screen.
class MyProgressScreen extends StatefulWidget {
  const MyProgressScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MyProgressScreen> createState() => _MyProgressScreenState();
}

class _MyProgressScreenState extends State<MyProgressScreen> {
  late Future<_Mine> _data = _load();

  Future<_Mine> _load() async {
    final Member member = await widget.api.currentMember();
    final List<Visit> visits = await widget.api.visits(member.id);
    final List<InBodyReading> readings =
        await widget.api.inBodyReadings(member.id);
    final MemberGoal goal = await widget.api.memberGoal(member.id);
    return _Mine(
      member: member,
      visits: visits,
      readings: readings,
      goal: goal,
    );
  }

  void _reload() {
    setState(() {
      _data = _load();
    });
  }

  Future<void> _openDashboard(String memberId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            InBodyDashboardScreen(api: widget.api, memberId: memberId),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  Future<void> _scan(String memberId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            InBodyCaptureScreen(
              api: widget.api,
              memberId: memberId,
              aiReader: GeminiInBodyReader(),
            ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_Mine>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_Mine> snap) {
            final _Mine? mine = snap.data;
            if (mine == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.xxl),
              children: <Widget>[
                const ScreenHeader(
                  title: 'تقدّمي',
                  subtitle: 'كل اللي بيخصك في مكان واحد',
                ),
                // The goal card first, the scan second. The scan card's
                // button is the biggest, brightest thing on this tab and it
                // opens the camera, so a member who came to write down a goal
                // met a photo first. The card that never needs a camera leads.
                _goalCard(t, mine),
                const SizedBox(height: AppSpace.lg),
                // The rest between sets. This is the tab he opens between
                // exercises, so the timer lives here rather than behind its own
                // door: a phone in one hand and a bar in the other is no time
                // to go looking for a screen.
                RestTimerCard(memberId: mine.member.id),
                const SizedBox(height: AppSpace.lg),
                WaterCard(memberId: mine.member.id),
                const SizedBox(height: AppSpace.lg),
                _bodyCard(t, mine),
                const SizedBox(height: AppSpace.lg),
                _scanCard(t, mine),
                const SizedBox(height: AppSpace.lg),
                _visitsCard(t, mine),
                const SizedBox(height: AppSpace.lg),
                _trainingCard(t, mine),
                const SizedBox(height: AppSpace.lg),
                _liftWeightsCard(t, mine),
                const SizedBox(height: AppSpace.lg),
                _achievementsCard(t, mine),
              ],
            );
          },
        ),
      ),
    );
  }

  // --------------------------------------------------------- body progress

  /// The three numbers a member tracks, and the door to their history.
  ///
  /// It sits above the scan card because it is the summary, and the scan is how
  /// the summary grows. A member with no reading sees the sentence that says
  /// so rather than an empty card with three dashes in it.
  Widget _bodyCard(AppTokens t, _Mine mine) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        key: const Key('progress-body-card'),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (BuildContext context) => BodyAnalyticsScreen(
                api: widget.api,
                memberId: mine.member.id,
              ),
            ),
          );
          if (mounted) {
            _reload();
          }
        },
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
                child: GymIcon(GymIcons.steps, size: 22, color: t.action),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('تقدم الجسم', style: AppText.title(t, size: 16)),
                  const SizedBox(height: 2),
                  Text(
                    bodySummaryLine(mine.readings),
                    key: const Key('progress-body-line'),
                    style: AppText.caption(t, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- the scan

  Widget _scanCard(AppTokens t, _Mine mine) {
    final InBodyReading? latest = mine.latest;
    final String line = latest == null
        ? 'لسه مفيش قراية. اقرا ورقة الإن بودي وأول قراية هتظهر هنا.'
        : 'آخر قراية ${shortDate(latest.at)}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        gradient: true,
        onTap: () => _openDashboard(mine.member.id),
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
                child: GymIcon(GymIcons.flask, size: 22, color: t.action),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('تحليل الجسم (InBody)', style: AppText.title(t, size: 16)),
                  const SizedBox(height: 3),
                  Text(line, style: AppText.caption(t, size: 13)),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            AppButton(
              key: const Key('progress-scan'),
              label: 'قراية جديدة',
              tone: AppButtonTone.outline,
              arrow: false,
              expand: false,
              onPressed: () => _scan(mine.member.id),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------- the visits

  Widget _visitsCard(AppTokens t, _Mine mine) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        key: const Key('progress-visits-card'),
        // The number has a door: the visits behind it, month by month.
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => AttendanceHistoryScreen(
              api: widget.api,
              memberId: mine.member.id,
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('زياراتك الشهر ده',
                    style: AppText.caption(t, size: 13)),
                const SizedBox(height: 2),
                Text(
                  ltr('${mine.visitsThisMonth}'),
                  key: const Key('progress-visits'),
                  style: AppText.h1(t, size: 30),
                ),
              ],
            ),
            const Spacer(),
            // Beside the headline, never above it: the month is the number he
            // asked for, and the one before it is context. Flexible, because a
            // Row does not wrap and this sentence grows with the numbers.
            Flexible(
              child: Text(
                mine.visitsLastMonth == 0
                    ? 'الشهر اللي فات: مفيش زيارات'
                    : 'الشهر اللي فات: ${ltr('${mine.visitsLastMonth}')}',
                textAlign: TextAlign.end,
                style: AppText.caption(t, size: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- the goal

  /// The way into training, which used to sit on home. A session is recorded
  /// where progress is: the door to start one and the board of the ones he
  /// finished are both here.
  void _openGoalQuestions(_Mine mine) {
    final InBodyReading? latest = mine.latest;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => GoalQuestionnaireScreen(
          store: PrefsGoalStore(),
          startingWeightKg: latest?.of(InBodyField.weight),
          startingBodyFatPercent: latest?.of(InBodyField.bodyFatPercent),
          scanDate: latest?.at,
          onOpenCamera: () => _openDashboard(mine.member.id),
        ),
      ),
    );
  }

  Widget _trainingCard(AppTokens t, _Mine mine) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('تمرينك', style: AppText.title(t, size: 16)),
            const SizedBox(height: AppSpace.sm),
            _trainingRow(
              t,
              key: const Key('progress-start-workout'),
              icon: Icons.play_circle_outline,
              label: 'ابدأ تمرين',
              hint: 'اختار تمرينك وابدأ تسجيل المجموعات',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) =>
                      WorkoutCategoriesScreen(api: widget.api),
                ),
              ),
            ),
            const Divider(height: 18),
            _trainingRow(
              t,
              key: const Key('progress-workout-board'),
              icon: Icons.calendar_month_outlined,
              label: 'تمارينك يوم بيوم',
              hint: 'كل تمرين خلصته واليوم اللي خلصته فيه',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) =>
                      WorkoutHistoryScreen(api: widget.api),
                ),
              ),
            ),
            const Divider(height: 18),
            _trainingRow(
              t,
              key: const Key('progress-workout-analytics'),
              icon: Icons.insights_outlined,
              label: 'تحليل التمارين',
              hint: 'كم مرة تمرنت في الأسبوع، وآخر تمارينك',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) => WorkoutAnalyticsScreen(
                    api: widget.api,
                    memberId: mine.member.id,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The weights he lifts, on their own list.
  ///
  /// It sits beside the training card and not inside it: a session is what he
  /// did that day, a weight on a machine is a number that moves over months,
  /// and the two are counted differently. The card is a door and says what is
  /// behind it; it carries no figure of its own, because the number only means
  /// something next to the machine it was lifted on.
  Widget _liftWeightsCard(AppTokens t, _Mine mine) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        key: const Key('progress-my-exercises-card'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                MyExercisesScreen(memberId: mine.member.id),
          ),
        ),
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
                child: Icon(Icons.fitness_center, size: 22, color: t.action),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('تماريني', style: AppText.label(t, size: 15)),
                  const SizedBox(height: 2),
                  Text(
                    'التمرين والوزن اللي لعبت بيه، مش وزن جسمك',
                    style: AppText.caption(t, size: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left, size: 20, color: t.textMuted),
          ],
        ),
      ),
    );
  }


  Widget _achievementsCard(AppTokens t, _Mine mine) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        key: const Key('progress-achievements-card'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) => AchievementsScreen(
              api: widget.api,
              memberId: mine.member.id,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Center(
                child: GymIcon(GymIcons.star, size: 22, color: t.accentInk),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('إنجازاتك', style: AppText.title(t, size: 16)),
                  const SizedBox(height: 2),
                  Text(
                    'اللي عملته فعلا، واللي لسه فاضل',
                    style: AppText.caption(t, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _trainingRow(
    AppTokens t, {
    required Key key,
    required IconData icon,
    required String label,
    required String hint,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: t.action),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: AppText.label(t, size: 14)),
                  const SizedBox(height: 2),
                  Text(hint, style: AppText.caption(t, size: 13)),
                ],
              ),
            ),
            Icon(Icons.chevron_left, size: 18, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _goalCard(AppTokens t, _Mine mine) {
    final MemberGoal goal = mine.goal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        // The questions are the door now, not the scan: a member with no sheet
        // can set a goal, and the camera is offered inside for the ones who
        // have one.
        onTap: () => _openGoalQuestions(mine),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('أهدافك', style: AppText.title(t, size: 16)),
            const SizedBox(height: AppSpace.sm),
            if (goal.isEmpty)
              Text(
                'جاوب على أسئلة قليلة ونحسب سعراتك، ومن غير ما تحتاج قراية إن بودي.',
                style: AppText.caption(t, size: 13),
              )
            else
              Row(
                children: <Widget>[
                  if (goal.targetWeight != null)
                    _figure(t, 'هدف الوزن', plainFigure(goal.targetWeight!), 'كجم'),
                  if (goal.targetWeight != null && goal.targetMuscle != null)
                    const SizedBox(width: AppSpace.xl),
                  if (goal.targetMuscle != null)
                    _figure(
                        t, 'هدف العضلات', plainFigure(goal.targetMuscle!), 'كجم'),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _figure(AppTokens t, String label, String value, String unit) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.caption(t, size: 13)),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(
                text: ltr(value),
                style: AppText.h2(t, size: 20),
              ),
              TextSpan(
                text: ' $unit',
                style: AppText.caption(t, size: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

}

/// What the tab reads once, so no two blocks on it can disagree.
class _Mine {
  const _Mine({
    required this.member,
    required this.visits,
    required this.readings,
    required this.goal,
  });

  final Member member;
  final List<Visit> visits;
  final List<InBodyReading> readings;
  final MemberGoal goal;

  /// Oldest and newest reading. The list arrives oldest-first.
  InBodyReading? get first => readings.isEmpty ? null : readings.first;

  InBodyReading? get latest => readings.isEmpty ? null : readings.last;

  int get visitsThisMonth => member.visitsThisMonth;

  /// The month before this one, counted from the same visit list, so the two
  /// figures cannot come from different places.
  int get visitsLastMonth {
    final DateTime now = DateTime.now();
    final int y = now.month == 1 ? now.year - 1 : now.year;
    final int m = now.month == 1 ? 12 : now.month - 1;
    return visits
        .where((Visit v) =>
            v.startedAt.year == y && v.startedAt.month == m)
        .length;
  }
}

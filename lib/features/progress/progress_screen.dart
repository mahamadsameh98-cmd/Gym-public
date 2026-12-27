import '../../widgets/app_button.dart';
import '../referrals/referral_screen.dart';
import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/member.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/progress.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/surface_card.dart';
import '../visits/visit_history_screen.dart';

/// "تقدمي": what the member's visits add up to. One tap from home, built from
/// the same visit record the history screen uses, so the two never disagree.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  late Future<_Progress> _data = _load();

  Future<_Progress> _load() async {
    final Member member = await widget.api.currentMember();
    final List<Visit> visits = await widget.api.visits(member.id);
    return _Progress(visits: visits, member: member);
  }

  @override
  Widget build(BuildContext context) {
    return _body(context);
  }

  Widget _body(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_Progress>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_Progress> snap) {
            final _Progress? data = snap.data;
            if (data == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: 'تقدمي',
                  subtitle: 'آخر 4 أسابيع',
                  trailing: IconButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            VisitHistoryScreen(api: widget.api),
                      ),
                    ),
                    icon: GymIcon(GymIcons.clock, size: 20, color: t.textFaint),
                  ),
                ),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppButton(
                        label: 'نقاطي',
                        tone: AppButtonTone.outline,
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) =>
                                    const ReferralScreen(pointsOnly: true))))),
                _hero(t, data),
                const SectionHeader(title: 'الزيارات بالأسبوع'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children:
                          List<Widget>.generate(data.weeks.length, (int i) {
                        // Right to left, this week is the first column a
                        // reader meets: the list is oldest-first, so the bar
                        // order is flipped rather than the data.
                        final int w = data.weeks.length - 1 - i;
                        final int count = data.weeks[w];
                        final int peak = data.peak;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Column(
                              children: <Widget>[
                                Text('$count',
                                    style: AppText.label(t, size: 12.5)),
                                const SizedBox(height: 6),
                                Container(
                                  height:
                                      peak == 0 ? 6 : 18 + (88 * count / peak),
                                  decoration: BoxDecoration(
                                    color: w == data.weeks.length - 1
                                        ? t.action
                                        : t.actionSoft,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.sm),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  w == data.weeks.length - 1
                                      ? 'هذا الأسبوع'
                                      : 'أسبوع ${data.weeks.length - w}',
                                  style: AppText.caption(t, size: 13),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
                const SectionHeader(title: 'الأرقام'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.dumbbell,
                          value: '${data.monthVisits}',
                          label: 'زيارة الشهر',
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.clock,
                          value: '${data.hours}',
                          label: 'ساعة تمرين',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text('الجيم المفضل',
                                style: AppText.label(t, size: 13.5)),
                            const Spacer(),
                            Text(data.topGym,
                                style: AppText.caption(t, size: 13).copyWith(
                                  color: t.text,
                                )),
                          ],
                        ),
                        const SizedBox(height: AppSpace.md),
                        Row(
                          children: <Widget>[
                            Text('تقييمك المتوسط',
                                style: AppText.label(t, size: 13.5)),
                            const Spacer(),
                            Text(data.averageRating,
                                style: AppText.caption(t, size: 13).copyWith(
                                  color: t.text,
                                )),
                          ],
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

  Widget _hero(AppTokens t, _Progress data) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: Row(
        children: <Widget>[
          ProgressRing(
            value: data.streakGoal,
            size: 92,
            stroke: 8,
            label: '${data.streak}',
            caption: 'أيام متتالية',
            color: Colors.white,
            track: Colors.white.withValues(alpha: 0.18),
            cap: t.accent,
          ),
          const SizedBox(width: AppSpace.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('استمرارك', style: AppText.overline(t)),
                const SizedBox(height: AppSpace.sm),
                Text(
                  'كمّل كده',
                  style: AppText.h1(t, size: 26).copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'آخر زيارة ${data.lastVisit}',
                  style: AppText.caption(t, size: 13).copyWith(
                    color: t.onBannerMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress {
  _Progress({required this.visits, required this.member});

  final List<Visit> visits;
  final Member member;

  /// Visits per week, oldest first, the last entry being this week.
  List<int> get weeks {
    final List<int> out = <int>[0, 0, 0, 0];
    final DateTime now = DateTime.now();
    for (final Visit v in visits) {
      final int days = now.difference(v.startedAt).inDays;
      final int bucket = days ~/ 7;
      if (bucket >= 0 && bucket < 4) {
        out[3 - bucket]++;
      }
    }
    return out;
  }

  int get peak => weeks.fold<int>(0, (int m, int w) => w > m ? w : m);

  int get monthVisits => visits
      .where((Visit v) =>
          v.startedAt.month == DateTime.now().month &&
          v.startedAt.year == DateTime.now().year)
      .length;

  int get hours =>
      visits.fold<int>(0, (int sum, Visit v) => sum + v.minutes) ~/ 60;

  String get topGym {
    final Map<String, int> counts = <String, int>{};
    for (final Visit v in visits) {
      counts[v.gymName] = (counts[v.gymName] ?? 0) + 1;
    }
    if (counts.isEmpty) {
      return '—';
    }
    return counts.entries
        .reduce((MapEntry<String, int> a, MapEntry<String, int> b) =>
            a.value >= b.value ? a : b)
        .key;
  }

  String get averageRating {
    final List<int> rated =
        visits.where((Visit v) => v.rated).map((Visit v) => v.rating!).toList();
    if (rated.isEmpty) {
      return 'لسه مفيش';
    }
    final double avg =
        rated.fold<int>(0, (int s, int r) => s + r) / rated.length;
    return '${avg.toStringAsFixed(1)} من 5';
  }

  int get streak => visitStreak(visits.map((Visit v) => v.startedAt));

  double get streakGoal => (streak / 7).clamp(0.0, 1.0);

  String get lastVisit {
    if (visits.isEmpty) {
      return '—';
    }
    return dayMonth(visits.first.startedAt);
  }
}
